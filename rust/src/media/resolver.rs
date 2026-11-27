//! Resolver trait and registry.

use std::{future::Future, pin::Pin};

use reqwest::Url;

use super::{
    types::{
        MediaReference, MediaResolveError, MediaSourceKind, ResolvedMedia,
        classify, parse_http_url,
    },
    resolvers::VidhideResolver,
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
}

impl MediaResolverRegistry {
    /// Creates a registry with the currently implemented built-in resolvers.
    pub fn new() -> Self {
        // Bundled roots, like the rest of the engine: the platform verifier
        // needs JNI setup that a Rust library inside a Flutter app lacks.
        let client = reqwest::Client::builder()
            .connect_timeout(std::time::Duration::from_secs(10))
            .timeout(std::time::Duration::from_secs(20))
            .tls_certs_only(crate::extension::api::http::bundled_roots())
            .build()
            .unwrap_or_default();
        Self::with_resolvers(vec![Box::new(VidhideResolver::new(client))])
    }

    /// Creates a registry with a caller-supplied set of resolvers.
    ///
    /// This is useful for adding providers without changing the registry.
    pub fn with_resolvers(resolvers: Vec<Box<dyn MediaResolver>>) -> Self {
        Self { resolvers }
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

        if let Some(resolver) = self.resolvers.iter().find(|resolver| resolver.supports(&url)) {
            return resolver.resolve(reference).await;
        }

        Err(MediaResolveError::UnsupportedProvider(reference.url.clone()))
    }

    /// Returns the registered resolver identifiers in registration order.
    pub fn resolver_names(&self) -> Vec<&'static str> {
        self.resolvers.iter().map(|resolver| resolver.name()).collect()
    }
}

impl Default for MediaResolverRegistry {
    fn default() -> Self {
        Self::new()
    }
}

#[cfg(test)]
mod tests {
    use std::collections::BTreeMap;

    use super::*;
    use crate::media::MediaFormat;

    #[tokio::test]
    async fn resolves_direct_media_without_a_provider_resolver() {
        let registry = MediaResolverRegistry::with_resolvers(Vec::new());
        let reference = MediaReference {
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
            url: "https://unknown.example/embed/123".into(),
            label: None,
            headers: BTreeMap::new(),
        };

        assert!(matches!(
            registry.resolve(&reference).await,
            Err(MediaResolveError::UnsupportedProvider(_))
        ));
    }

    #[test]
    fn default_registry_registers_vidhide() {
        let registry = MediaResolverRegistry::default();
        assert_eq!(registry.resolver_names(), vec!["vidhide"]);
    }
}
