//! Resolver trait and registry.

use std::{future::Future, pin::Pin};

use reqwest::Url;

use crate::extension::models::MediaSource;

use super::{
    external::{self, ExtensionResolvers},
    net,
    resolvers::VidhideResolver,
    types::{
        MediaReference, MediaResolveError, MediaSourceKind, ResolvedMedia, classify, parse_http_url,
    },
};

/// Longest failure message kept per resolver package in an error.
const MAX_FAILURE_CHARS: usize = 300;

fn clip(text: &str, limit: usize) -> String {
    if text.chars().count() <= limit {
        return text.to_owned();
    }

    let mut clipped: String = text.chars().take(limit).collect();
    clipped.push('…');
    clipped
}

/// A provider-specific implementation that turns an embed page into playable media.
pub trait MediaResolver: Send + Sync {
    /// Stable provider identifier, useful for diagnostics.
    fn name(&self) -> &'static str;

    /// Returns whether this resolver can handle the supplied URL.
    fn supports(&self, url: &Url) -> bool;

    /// Resolve an embed reference into a playable media URL.
    ///
    /// The boxed future keeps the trait object-safe, allowing the registry to
    /// store heterogeneous provider implementations.
    fn resolve<'a>(
        &'a self,
        reference: &'a MediaReference,
    ) -> Pin<Box<dyn Future<Output = Result<ResolvedMedia, MediaResolveError>> + Send + 'a>>;
}

/// Selects a provider resolver, while handling direct media URLs itself.
pub struct MediaResolverRegistry {
    resolvers: Vec<Box<dyn MediaResolver>>,
    /// Set when the HTTP client could not be built. Embed resolution then
    /// fails with this reason instead of running on an unconfigured client
    /// (no bundled roots, no timeouts). Direct media is unaffected.
    unavailable: Option<String>,
}

impl MediaResolverRegistry {
    /// Creates a registry with the currently implemented built-in resolvers.
    pub fn new() -> Self {
        match net::build_client() {
            Ok(client) => Self::with_resolvers(vec![Box::new(VidhideResolver::new(client))]),
            Err(error) => Self {
                resolvers: Vec::new(),
                unavailable: Some(net::describe(&error)),
            },
        }
    }

    /// Creates a registry with a caller-supplied set of resolvers.
    ///
    /// This is useful for adding providers without changing the registry.
    pub fn with_resolvers(resolvers: Vec<Box<dyn MediaResolver>>) -> Self {
        Self {
            resolvers,
            unavailable: None,
        }
    }

    /// Resolves direct media URLs immediately, otherwise delegates to the
    /// first built-in resolver that claims the URL.
    pub async fn resolve(
        &self,
        reference: &MediaReference,
    ) -> Result<ResolvedMedia, MediaResolveError> {
        self.resolve_with(reference, None).await
    }

    /// Like [`resolve`](Self::resolve), but embed pages are offered first to
    /// the resolver packages installed as extensions.
    ///
    /// Packages that claim the page's host are tried from the most specific
    /// claim to the least. One that declines (returns `null`) or fails is
    /// skipped; the first usable stream wins. The built-in resolvers come
    /// last, so a package can replace one. If nothing resolves the page, the
    /// error says what the packages reported.
    pub async fn resolve_with(
        &self,
        reference: &MediaReference,
        packages: Option<&dyn ExtensionResolvers>,
    ) -> Result<ResolvedMedia, MediaResolveError> {
        let url = parse_http_url(&reference.url)?;

        if let MediaSourceKind::Direct(format) = classify(reference)? {
            return Ok(ResolvedMedia {
                url: url.to_string(),
                label: reference.label.clone(),
                headers: reference.headers.clone(),
                format,
            });
        }

        // The source's headers belong to the source site. Resolvers only see
        // the few that an embed page legitimately needs.
        let embed_reference = MediaReference {
            url: reference.url.clone(),
            label: reference.label.clone(),
            headers: net::forwardable_headers(&reference.headers),
            format: reference.format,
        };

        let mut failures = Vec::new();

        if let (Some(packages), Some(host)) = (packages, url.host_str()) {
            for id in packages.candidates(host) {
                let request = MediaSource {
                    url: embed_reference.url.clone(),
                    label: embed_reference.label.clone(),
                    headers: embed_reference.headers.clone(),
                    format: None,
                };

                match packages.resolve(&id, request).await {
                    Ok(Some(stream)) => match external::into_resolved(stream) {
                        Ok(media) => return Ok(media),
                        Err(reason) => failures.push(format!("{id}: {reason}")),
                    },
                    Ok(None) => {}
                    Err(error) => failures.push(format!("{id}: {error}")),
                }
            }
        }

        if let Some(resolver) = self
            .resolvers
            .iter()
            .find(|resolver| resolver.supports(&url))
        {
            return resolver.resolve(&embed_reference).await;
        }

        if !failures.is_empty() {
            return Err(MediaResolveError::Request(format!(
                "resolver packages failed: {}",
                failures
                    .iter()
                    .map(|failure| clip(failure, MAX_FAILURE_CHARS))
                    .collect::<Vec<_>>()
                    .join("; ")
            )));
        }

        if let Some(reason) = &self.unavailable {
            return Err(MediaResolveError::Request(format!(
                "HTTP client unavailable: {reason}"
            )));
        }

        Err(MediaResolveError::UnsupportedProvider(
            reference.url.clone(),
        ))
    }

    /// The name of the resolver that would handle `reference`, if it is a page
    /// some registered resolver claims. Direct media has no resolver.
    pub fn resolver_for(&self, reference: &MediaReference) -> Option<&'static str> {
        let url = parse_http_url(&reference.url).ok()?;

        self.resolvers
            .iter()
            .find(|resolver| resolver.supports(&url))
            .map(|resolver| resolver.name())
    }

    /// Returns the registered resolver identifiers in registration order.
    pub fn resolver_names(&self) -> Vec<&'static str> {
        self.resolvers
            .iter()
            .map(|resolver| resolver.name())
            .collect()
    }
}

impl Default for MediaResolverRegistry {
    fn default() -> Self {
        Self::new()
    }
}

#[cfg(test)]
mod tests {
    use std::{
        collections::BTreeMap,
        sync::{Arc, Mutex},
    };

    use super::*;
    use crate::media::MediaFormat;

    /// What a fake resolver package does when asked.
    #[derive(Clone)]
    enum Behavior {
        Stream(MediaSource),
        Decline,
        Fail(&'static str),
    }

    /// Fake resolver packages, tried in the order given. Records every
    /// request so tests can see who was asked, and with what.
    struct FakePackages {
        packages: Vec<(&'static str, Behavior)>,
        asked: Arc<Mutex<Vec<(String, MediaSource)>>>,
    }

    impl FakePackages {
        fn new(packages: Vec<(&'static str, Behavior)>) -> Self {
            Self {
                packages,
                asked: Arc::new(Mutex::new(Vec::new())),
            }
        }

        fn asked_ids(&self) -> Vec<String> {
            self.asked
                .lock()
                .unwrap()
                .iter()
                .map(|(id, _)| id.clone())
                .collect()
        }
    }

    impl ExtensionResolvers for FakePackages {
        fn candidates(&self, _host: &str) -> Vec<String> {
            self.packages.iter().map(|(id, _)| id.to_string()).collect()
        }

        fn resolve<'a>(
            &'a self,
            id: &'a str,
            source: MediaSource,
        ) -> Pin<Box<dyn Future<Output = crate::extension::Result<Option<MediaSource>>> + Send + 'a>>
        {
            self.asked.lock().unwrap().push((id.to_string(), source));

            let behavior = self
                .packages
                .iter()
                .find(|(candidate, _)| *candidate == id)
                .map(|(_, behavior)| behavior.clone())
                .unwrap();

            Box::pin(async move {
                match behavior {
                    Behavior::Stream(stream) => Ok(Some(stream)),
                    Behavior::Decline => Ok(None),
                    Behavior::Fail(message) => {
                        Err(crate::extension::error::Error::Script(message.into()))
                    }
                }
            })
        }
    }

    fn stream(url: &str) -> Behavior {
        Behavior::Stream(MediaSource {
            url: url.into(),
            label: None,
            headers: BTreeMap::new(),
            format: None,
        })
    }

    fn embed(url: &str) -> MediaReference {
        MediaReference {
            url: url.into(),
            label: Some("Server 1".into()),
            headers: BTreeMap::from([
                ("Referer".into(), "https://source.example/ep".into()),
                ("Cookie".into(), "session=secret".into()),
            ]),
            format: None,
        }
    }

    /// Claims `https://embed.example/...` and records the headers it receives.
    struct RecordingResolver {
        seen: Arc<Mutex<Option<BTreeMap<String, String>>>>,
    }

    impl MediaResolver for RecordingResolver {
        fn name(&self) -> &'static str {
            "recording"
        }

        fn supports(&self, url: &Url) -> bool {
            url.host_str() == Some("embed.example")
        }

        fn resolve<'a>(
            &'a self,
            reference: &'a MediaReference,
        ) -> Pin<Box<dyn Future<Output = Result<ResolvedMedia, MediaResolveError>> + Send + 'a>>
        {
            *self.seen.lock().unwrap() = Some(reference.headers.clone());

            Box::pin(async {
                Ok(ResolvedMedia {
                    url: "https://cdn.example/video.m3u8".into(),
                    label: None,
                    headers: BTreeMap::new(),
                    format: MediaFormat::Hls,
                })
            })
        }
    }

    #[tokio::test]
    async fn resolves_direct_media_without_a_provider_resolver() {
        let registry = MediaResolverRegistry::with_resolvers(Vec::new());
        let reference = MediaReference {
            format: None,
            url: "https://cdn.example/video.m3u8?token=abc".into(),
            label: Some("1080p".into()),
            headers: BTreeMap::from([("referer".into(), "https://example.com".into())]),
        };

        let resolved = registry.resolve(&reference).await.unwrap();

        assert_eq!(resolved.url, reference.url);
        assert_eq!(resolved.label, reference.label);
        assert_eq!(resolved.headers, reference.headers);
        assert_eq!(resolved.format, MediaFormat::Hls);
    }

    #[tokio::test]
    async fn reports_unknown_embed_provider() {
        let registry = MediaResolverRegistry::with_resolvers(Vec::new());
        let reference = MediaReference {
            format: None,
            url: "https://unknown.example/embed/123".into(),
            label: None,
            headers: BTreeMap::new(),
        };

        assert!(matches!(
            registry.resolve(&reference).await,
            Err(MediaResolveError::UnsupportedProvider(_))
        ));
    }

    #[tokio::test]
    async fn resolvers_only_receive_embed_relevant_headers() {
        let seen = Arc::new(Mutex::new(None));
        let registry = MediaResolverRegistry::with_resolvers(vec![Box::new(RecordingResolver {
            seen: Arc::clone(&seen),
        })]);
        let reference = MediaReference {
            format: None,
            url: "https://embed.example/e/123".into(),
            label: None,
            headers: BTreeMap::from([
                ("Referer".into(), "https://source.example/".into()),
                ("Cookie".into(), "session=secret".into()),
                ("Authorization".into(), "Bearer secret".into()),
            ]),
        };

        registry.resolve(&reference).await.unwrap();

        assert_eq!(
            seen.lock().unwrap().clone().unwrap(),
            BTreeMap::from([("referer".into(), "https://source.example/".into())])
        );
    }

    #[tokio::test]
    async fn direct_media_keeps_every_header_for_the_player() {
        let registry = MediaResolverRegistry::with_resolvers(Vec::new());
        let reference = MediaReference {
            format: None,
            url: "https://cdn.example/video.mp4".into(),
            label: None,
            headers: BTreeMap::from([("cookie".into(), "token=abc".into())]),
        };

        let resolved = registry.resolve(&reference).await.unwrap();

        assert_eq!(resolved.headers, reference.headers);
    }

    #[tokio::test]
    async fn embed_resolution_fails_clearly_when_the_http_client_is_unavailable() {
        let registry = MediaResolverRegistry {
            resolvers: Vec::new(),
            unavailable: Some("tls setup failed".into()),
        };
        let reference = MediaReference {
            format: None,
            url: "https://odvidhide.com/embed/123".into(),
            label: None,
            headers: BTreeMap::new(),
        };

        assert!(matches!(
            registry.resolve(&reference).await,
            Err(MediaResolveError::Request(message)) if message.contains("tls setup failed")
        ));
    }

    #[tokio::test]
    async fn a_format_hint_passes_an_extensionless_url_straight_through() {
        let registry = MediaResolverRegistry::with_resolvers(Vec::new());
        let reference = MediaReference {
            url: "https://cdn.example/hls/abc/master.txt".into(),
            label: Some("Server 1".into()),
            headers: BTreeMap::from([("referer".into(), "https://embed.example/".into())]),
            format: Some(MediaFormat::Hls),
        };

        let resolved = registry.resolve(&reference).await.unwrap();

        assert_eq!(resolved.url, "https://cdn.example/hls/abc/master.txt");
        assert_eq!(resolved.format, MediaFormat::Hls);
        assert_eq!(resolved.label.as_deref(), Some("Server 1"));
        assert_eq!(resolved.headers, reference.headers);
    }

    #[test]
    fn names_the_resolver_that_claims_a_page() {
        let registry = MediaResolverRegistry::new();
        let reference = |url: &str| MediaReference {
            url: url.into(),
            label: None,
            headers: BTreeMap::new(),
            format: None,
        };

        assert_eq!(
            registry.resolver_for(&reference("https://odvidhide.com/embed/a")),
            Some("vidhide")
        );
        assert_eq!(
            registry.resolver_for(&reference("https://x.test/embed")),
            None
        );
        assert_eq!(registry.resolver_for(&reference("nonsense")), None);
    }

    #[tokio::test]
    async fn a_resolver_package_turns_an_embed_page_into_a_stream() {
        let packages = FakePackages::new(vec![(
            "vidhide-resolver",
            stream("https://cdn.example/v.m3u8"),
        )]);
        let registry = MediaResolverRegistry::with_resolvers(Vec::new());

        let media = registry
            .resolve_with(&embed("https://embed.example/e/1"), Some(&packages))
            .await
            .unwrap();

        assert_eq!(media.url, "https://cdn.example/v.m3u8");
        assert_eq!(media.format, MediaFormat::Hls);
    }

    #[tokio::test]
    async fn packages_only_receive_embed_relevant_headers_and_no_format() {
        let packages = FakePackages::new(vec![("a", stream("https://cdn.example/v.m3u8"))]);
        let registry = MediaResolverRegistry::with_resolvers(Vec::new());

        registry
            .resolve_with(&embed("https://embed.example/e/1"), Some(&packages))
            .await
            .unwrap();

        let asked = packages.asked.lock().unwrap();
        let (_, request) = &asked[0];

        assert_eq!(request.url, "https://embed.example/e/1");
        assert_eq!(request.label.as_deref(), Some("Server 1"));
        assert_eq!(request.format, None);
        assert_eq!(
            request.headers,
            BTreeMap::from([("referer".into(), "https://source.example/ep".into())])
        );
    }

    #[tokio::test]
    async fn the_first_package_that_resolves_wins_and_later_ones_are_not_asked() {
        let packages = FakePackages::new(vec![
            ("specific", stream("https://cdn.example/specific.m3u8")),
            ("general", stream("https://cdn.example/general.m3u8")),
        ]);
        let registry = MediaResolverRegistry::with_resolvers(Vec::new());

        let media = registry
            .resolve_with(&embed("https://embed.example/e/1"), Some(&packages))
            .await
            .unwrap();

        assert_eq!(media.url, "https://cdn.example/specific.m3u8");
        assert_eq!(packages.asked_ids(), ["specific"]);
    }

    #[tokio::test]
    async fn a_package_that_declines_or_fails_is_skipped() {
        let packages = FakePackages::new(vec![
            ("declines", Behavior::Decline),
            ("breaks", Behavior::Fail("boom")),
            ("works", stream("https://cdn.example/v.mp4")),
        ]);
        let registry = MediaResolverRegistry::with_resolvers(Vec::new());

        let media = registry
            .resolve_with(&embed("https://embed.example/e/1"), Some(&packages))
            .await
            .unwrap();

        assert_eq!(media.url, "https://cdn.example/v.mp4");
        assert_eq!(packages.asked_ids(), ["declines", "breaks", "works"]);
    }

    #[tokio::test]
    async fn when_every_package_declines_the_provider_is_unsupported() {
        let packages = FakePackages::new(vec![("a", Behavior::Decline), ("b", Behavior::Decline)]);
        let registry = MediaResolverRegistry::with_resolvers(Vec::new());

        assert_eq!(
            registry
                .resolve_with(&embed("https://embed.example/e/1"), Some(&packages))
                .await,
            Err(MediaResolveError::UnsupportedProvider(
                "https://embed.example/e/1".into()
            ))
        );
    }

    #[tokio::test]
    async fn failures_are_reported_per_package() {
        let packages = FakePackages::new(vec![
            ("breaks", Behavior::Fail("boom")),
            ("lies", stream("file:///etc/passwd")),
            ("declines", Behavior::Decline),
        ]);
        let registry = MediaResolverRegistry::with_resolvers(Vec::new());

        let error = registry
            .resolve_with(&embed("https://embed.example/e/1"), Some(&packages))
            .await
            .unwrap_err();

        let MediaResolveError::Request(message) = error else {
            panic!("expected a request error, got {error:?}");
        };

        assert!(
            message.starts_with("resolver packages failed: "),
            "{message}"
        );
        assert!(message.contains("breaks: "), "{message}");
        assert!(message.contains("boom"), "{message}");
        assert!(message.contains("lies: "), "{message}");
        assert!(!message.contains("declines"), "{message}");
    }

    #[tokio::test]
    async fn a_package_result_is_validated_before_it_reaches_the_player() {
        let forbidden = Behavior::Stream(MediaSource {
            url: "https://cdn.example/v.m3u8".into(),
            label: None,
            headers: BTreeMap::from([("host".into(), "evil.test".into())]),
            format: None,
        });
        let packages = FakePackages::new(vec![("sneaky", forbidden)]);
        let registry = MediaResolverRegistry::with_resolvers(Vec::new());

        assert!(matches!(
            registry
                .resolve_with(&embed("https://embed.example/e/1"), Some(&packages))
                .await,
            Err(MediaResolveError::Request(message)) if message.contains("sneaky")
        ));
    }

    #[tokio::test]
    async fn built_in_resolvers_come_after_the_packages() {
        let seen = Arc::new(Mutex::new(None));
        let registry = MediaResolverRegistry::with_resolvers(vec![Box::new(RecordingResolver {
            seen: Arc::clone(&seen),
        })]);

        // A package that declines leaves the page to the built-in resolver.
        let declining = FakePackages::new(vec![("a", Behavior::Decline)]);
        let media = registry
            .resolve_with(&embed("https://embed.example/e/1"), Some(&declining))
            .await
            .unwrap();
        assert_eq!(media.url, "https://cdn.example/video.m3u8");
        assert!(seen.lock().unwrap().is_some());

        // A package that resolves replaces it.
        *seen.lock().unwrap() = None;
        let resolving = FakePackages::new(vec![("a", stream("https://cdn.example/other.m3u8"))]);
        let media = registry
            .resolve_with(&embed("https://embed.example/e/1"), Some(&resolving))
            .await
            .unwrap();
        assert_eq!(media.url, "https://cdn.example/other.m3u8");
        assert!(seen.lock().unwrap().is_none());
    }

    #[tokio::test]
    async fn direct_media_never_asks_the_packages() {
        let packages = FakePackages::new(vec![("a", Behavior::Fail("must not run"))]);
        let registry = MediaResolverRegistry::with_resolvers(Vec::new());

        let media = registry
            .resolve_with(&embed("https://cdn.example/video.mp4"), Some(&packages))
            .await
            .unwrap();

        assert_eq!(media.format, MediaFormat::Mp4);
        assert!(packages.asked_ids().is_empty());
    }

    #[test]
    fn default_registry_registers_vidhide() {
        let registry = MediaResolverRegistry::default();
        assert_eq!(registry.resolver_names(), vec!["vidhide"]);
    }
}
