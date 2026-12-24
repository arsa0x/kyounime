//! Turns a media reference into playable media.
//!
//! Direct media is returned as is. An embed page is read by the `resolve` of
//! the extension that returned it; the core knows no provider of its own.

use crate::extension::models::MediaSource;

use super::{
    external::{self, ExtensionResolver},
    types::{
        MediaReference, MediaResolveError, MediaSourceKind, ResolvedMedia, classify, parse_http_url,
    },
};

/// Longest failure message of an extension kept in an error.
const MAX_FAILURE_CHARS: usize = 300;

fn clip(text: &str, limit: usize) -> String {
    if text.chars().count() <= limit {
        return text.to_owned();
    }

    let mut clipped: String = text.chars().take(limit).collect();
    clipped.push('…');
    clipped
}

/// Resolves direct media URLs immediately, otherwise asks `owner` (the
/// extension that returned the page, and its id) to resolve it.
///
/// A page is unsupported when there is no owner to ask, or the owner has no
/// `resolve` or declines (returns `null`). If the owner fails, or returns a
/// stream that is not safe to play, the error says what it reported.
pub async fn resolve(
    reference: &MediaReference,
    owner: Option<(&dyn ExtensionResolver, &str)>,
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

    let unsupported = || MediaResolveError::UnsupportedProvider(reference.url.clone());
    let (extension, id) = owner.ok_or_else(unsupported)?;

    // The extension made this source itself, so it gets all of it.
    let request = MediaSource {
        url: reference.url.clone(),
        label: reference.label.clone(),
        headers: reference.headers.clone(),
        format: None,
    };

    let failure = match extension.resolve(id, request).await {
        Ok(Some(stream)) => match external::into_resolved(stream) {
            Ok(media) => return Ok(media),
            Err(reason) => reason,
        },
        Ok(None) => return Err(unsupported()),
        Err(error) => error.to_string(),
    };

    Err(MediaResolveError::Request(format!(
        "the extension could not resolve this page: {}",
        clip(&format!("{id}: {failure}"), MAX_FAILURE_CHARS)
    )))
}

#[cfg(test)]
mod tests {
    use std::{collections::BTreeMap, future::Future, pin::Pin, sync::Mutex};

    use super::*;
    use crate::media::MediaFormat;

    /// What a fake extension does when asked to resolve.
    #[derive(Clone)]
    enum Behavior {
        Stream(MediaSource),
        Decline,
        Fail(&'static str),
    }

    /// Records every request so tests can see who was asked, and with what.
    struct FakeExtension {
        behavior: Behavior,
        asked: Mutex<Vec<(String, MediaSource)>>,
    }

    impl FakeExtension {
        fn new(behavior: Behavior) -> Self {
            Self {
                behavior,
                asked: Mutex::new(Vec::new()),
            }
        }

        fn owner(&self) -> Option<(&dyn ExtensionResolver, &str)> {
            Some((self, "site"))
        }
    }

    impl ExtensionResolver for FakeExtension {
        fn resolve<'a>(
            &'a self,
            id: &'a str,
            source: MediaSource,
        ) -> Pin<Box<dyn Future<Output = crate::extension::Result<Option<MediaSource>>> + Send + 'a>>
        {
            self.asked.lock().unwrap().push((id.to_string(), source));
            let behavior = self.behavior.clone();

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

    #[tokio::test]
    async fn resolves_direct_media_without_an_extension() {
        let reference = MediaReference {
            format: None,
            url: "https://cdn.example/video.m3u8?token=abc".into(),
            label: Some("1080p".into()),
            headers: BTreeMap::from([("referer".into(), "https://example.com".into())]),
        };

        let resolved = resolve(&reference, None).await.unwrap();

        assert_eq!(resolved.url, reference.url);
        assert_eq!(resolved.label, reference.label);
        assert_eq!(resolved.headers, reference.headers);
        assert_eq!(resolved.format, MediaFormat::Hls);
    }

    #[tokio::test]
    async fn an_embed_page_without_an_owner_is_unsupported() {
        let reference = MediaReference {
            format: None,
            url: "https://unknown.example/embed/123".into(),
            label: None,
            headers: BTreeMap::new(),
        };

        assert!(matches!(
            resolve(&reference, None).await,
            Err(MediaResolveError::UnsupportedProvider(_))
        ));
    }

    #[tokio::test]
    async fn direct_media_keeps_every_header_for_the_player() {
        let reference = MediaReference {
            format: None,
            url: "https://cdn.example/video.mp4".into(),
            label: None,
            headers: BTreeMap::from([("cookie".into(), "token=abc".into())]),
        };

        let resolved = resolve(&reference, None).await.unwrap();

        assert_eq!(resolved.headers, reference.headers);
    }

    #[tokio::test]
    async fn a_format_hint_passes_an_extensionless_url_straight_through() {
        let reference = MediaReference {
            url: "https://cdn.example/hls/abc/master.txt".into(),
            label: Some("Server 1".into()),
            headers: BTreeMap::from([("referer".into(), "https://embed.example/".into())]),
            format: Some(MediaFormat::Hls),
        };

        let resolved = resolve(&reference, None).await.unwrap();

        assert_eq!(resolved.url, "https://cdn.example/hls/abc/master.txt");
        assert_eq!(resolved.format, MediaFormat::Hls);
        assert_eq!(resolved.label.as_deref(), Some("Server 1"));
        assert_eq!(resolved.headers, reference.headers);
    }

    #[tokio::test]
    async fn the_owning_extension_resolves_its_own_source() {
        let extension = FakeExtension::new(stream("https://cdn.example/v.m3u8"));
        let reference = embed("https://embed.example/e/1");

        let media = resolve(&reference, extension.owner()).await.unwrap();

        assert_eq!(media.url, "https://cdn.example/v.m3u8");
        assert_eq!(media.format, MediaFormat::Hls);

        let asked = extension.asked.lock().unwrap();
        let (id, request) = &asked[0];
        assert_eq!(id, "site");
        assert_eq!(request.headers, reference.headers);
    }

    #[tokio::test]
    async fn when_the_extension_declines_the_provider_is_unsupported() {
        let extension = FakeExtension::new(Behavior::Decline);

        assert_eq!(
            resolve(&embed("https://embed.example/e/1"), extension.owner()).await,
            Err(MediaResolveError::UnsupportedProvider(
                "https://embed.example/e/1".into()
            ))
        );
    }

    #[tokio::test]
    async fn extension_failures_and_unsafe_output_are_reported() {
        for behavior in [Behavior::Fail("boom"), stream("file:///etc/passwd")] {
            let extension = FakeExtension::new(behavior);
            let error = resolve(&embed("https://embed.example/e/1"), extension.owner())
                .await
                .unwrap_err();

            assert!(
                matches!(&error, MediaResolveError::Request(message) if message.contains("site: ")),
                "{error:?}"
            );
        }
    }

    #[tokio::test]
    async fn direct_media_never_asks_the_extension() {
        let extension = FakeExtension::new(Behavior::Fail("must not run"));

        let media = resolve(&embed("https://cdn.example/video.mp4"), extension.owner())
            .await
            .unwrap();

        assert_eq!(media.format, MediaFormat::Mp4);
        assert!(extension.asked.lock().unwrap().is_empty());
    }
}
