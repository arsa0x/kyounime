//! Resolver trait and registry.

use std::{future::Future, pin::Pin};

use reqwest::Url;

use super::{
    net,
    resolvers::VidhideResolver,
    types::{
        MediaReference, MediaResolveError, MediaSourceKind, ResolvedMedia, classify, parse_http_url,
    },
};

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
    /// first provider resolver that claims the URL.
    pub async fn resolve(
        &self,
        reference: &MediaReference,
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

        if let Some(resolver) = self
            .resolvers
            .iter()
            .find(|resolver| resolver.supports(&url))
        {
            // The source's headers belong to the source site. Resolvers only
            // see the few that an embed page legitimately needs.
            let embed_reference = MediaReference {
                url: reference.url.clone(),
                label: reference.label.clone(),
                headers: net::forwardable_headers(&reference.headers),
                format: reference.format,
            };

            return resolver.resolve(&embed_reference).await;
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

    #[test]
    fn default_registry_registers_vidhide() {
        let registry = MediaResolverRegistry::default();
        assert_eq!(registry.resolver_names(), vec!["vidhide"]);
    }
}
