//! Resolver packages: installed extensions that turn embed pages into streams.
//!
//! The registry asks them through [`ExtensionResolvers`], so the media module
//! does not depend on how extensions are run. A package claims hosts in its
//! manifest (`resolve_hosts`) and exports `resolve(source)`, which returns the
//! stream behind the page, or `null` when the page is not one it understands.

use std::{future::Future, pin::Pin};

use super::types::{MediaFormat, ResolvedMedia, parse_http_url};
use crate::extension::{
    Result as ExtensionResult, image_headers::normalize_headers, manager::ExtensionManager,
    models::MediaSource,
};

const MAX_URL_BYTES: usize = 8 * 1024;
const MAX_HEADERS: usize = 16;
const MAX_HEADER_VALUE_BYTES: usize = 4 * 1024;

/// Installed extensions that can resolve embed pages.
pub trait ExtensionResolvers: Send + Sync {
    /// Ids of the enabled extensions that claim `host`, most specific first.
    fn candidates(&self, host: &str) -> Vec<String>;

    /// Ask extension `id` to resolve `source`. `Ok(None)` means it declined.
    fn resolve<'a>(
        &'a self,
        id: &'a str,
        source: MediaSource,
    ) -> Pin<Box<dyn Future<Output = ExtensionResult<Option<MediaSource>>> + Send + 'a>>;
}

impl ExtensionResolvers for ExtensionManager {
    fn candidates(&self, host: &str) -> Vec<String> {
        self.resolver_candidates(host)
    }

    fn resolve<'a>(
        &'a self,
        id: &'a str,
        source: MediaSource,
    ) -> Pin<Box<dyn Future<Output = ExtensionResult<Option<MediaSource>>> + Send + 'a>> {
        Box::pin(async move { ExtensionManager::resolve(self, id, &source).await })
    }
}

/// Checks what a resolver package returned and makes it playable media.
///
/// The package is third-party code, so nothing it returns is trusted: the URL
/// must be http(s), and headers must be ones that are safe to hand to a
/// player. `Err` holds the reason, for the error the user sees.
pub(crate) fn into_resolved(source: MediaSource) -> Result<ResolvedMedia, String> {
    if source.url.len() > MAX_URL_BYTES {
        return Err(format!(
            "the stream URL is longer than {MAX_URL_BYTES} bytes"
        ));
    }

    let url = parse_http_url(&source.url).map_err(|error| error.to_string())?;

    if source.headers.len() > MAX_HEADERS {
        return Err(format!("more than {MAX_HEADERS} headers"));
    }

    if source
        .headers
        .values()
        .any(|value| value.len() > MAX_HEADER_VALUE_BYTES)
    {
        return Err(format!(
            "a header value is longer than {MAX_HEADER_VALUE_BYTES} bytes"
        ));
    }

    let headers = normalize_headers(&source.headers).map_err(|error| error.to_string())?;

    let format = source
        .format
        .map(MediaFormat::from)
        .or_else(|| MediaFormat::from_url(&url))
        .unwrap_or(MediaFormat::Unknown);

    Ok(ResolvedMedia {
        url: url.to_string(),
        label: source.label,
        headers,
        format,
    })
}

#[cfg(test)]
mod tests {
    use std::collections::BTreeMap;

    use super::*;
    use crate::extension::models::StreamFormat;

    fn source(url: &str) -> MediaSource {
        MediaSource {
            url: url.into(),
            label: None,
            headers: BTreeMap::new(),
            format: None,
        }
    }

    #[test]
    fn a_stream_with_a_known_extension_gets_its_format() {
        let media = into_resolved(source("https://cdn.example/a/video.m3u8?t=1")).unwrap();

        assert_eq!(media.format, MediaFormat::Hls);
        assert_eq!(media.url, "https://cdn.example/a/video.m3u8?t=1");
    }

    #[test]
    fn the_format_the_package_states_wins() {
        let media = into_resolved(MediaSource {
            format: Some(StreamFormat::Hls),
            label: Some("Server 1".into()),
            ..source("https://cdn.example/hls/abc/master.txt")
        })
        .unwrap();

        assert_eq!(media.format, MediaFormat::Hls);
        assert_eq!(media.label.as_deref(), Some("Server 1"));
    }

    #[test]
    fn an_unrecognizable_url_is_passed_on_as_unknown_for_the_player() {
        let media = into_resolved(source("https://cdn.example/stream/42")).unwrap();

        assert_eq!(media.format, MediaFormat::Unknown);
    }

    #[test]
    fn headers_are_normalized() {
        let media = into_resolved(MediaSource {
            headers: BTreeMap::from([("Referer".into(), "https://embed.example/".into())]),
            ..source("https://cdn.example/v.m3u8")
        })
        .unwrap();

        assert_eq!(
            media.headers,
            BTreeMap::from([("referer".into(), "https://embed.example/".into())])
        );
    }

    #[test]
    fn urls_that_are_not_http_are_refused() {
        for url in [
            "file:///etc/passwd",
            "javascript:alert(1)",
            "/relative/path",
            "",
        ] {
            assert!(into_resolved(source(url)).is_err(), "{url:?}");
        }
    }

    #[test]
    fn oversized_or_unsafe_output_is_refused() {
        let long_url = format!("https://cdn.example/{}", "a".repeat(MAX_URL_BYTES));
        assert!(into_resolved(source(&long_url)).is_err());

        let many: BTreeMap<String, String> = (0..=MAX_HEADERS)
            .map(|index| (format!("x-h{index}"), "v".into()))
            .collect();
        assert!(
            into_resolved(MediaSource {
                headers: many,
                ..source("https://cdn.example/v.m3u8")
            })
            .is_err()
        );

        let long_value = BTreeMap::from([("x-a".into(), "v".repeat(MAX_HEADER_VALUE_BYTES + 1))]);
        assert!(
            into_resolved(MediaSource {
                headers: long_value,
                ..source("https://cdn.example/v.m3u8")
            })
            .is_err()
        );

        for forbidden in ["host", "content-length", "transfer-encoding", "connection"] {
            let headers = BTreeMap::from([(forbidden.to_string(), "x".to_string())]);
            assert!(
                into_resolved(MediaSource {
                    headers,
                    ..source("https://cdn.example/v.m3u8")
                })
                .is_err(),
                "{forbidden}"
            );
        }
    }
}
