//! Shared types used by media-source resolvers.

use std::collections::BTreeMap;

use reqwest::Url;
use thiserror::Error;

use crate::extension::models::{MediaSource, StreamFormat};

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct MediaReference {
    pub url: String,
    pub label: Option<String>,
    pub headers: BTreeMap<String, String>,
    /// What the extension says `url` is, when it already is the stream.
    /// `None` or `Unknown` means "work it out from the URL".
    pub format: Option<MediaFormat>,
}

impl From<MediaSource> for MediaReference {
    fn from(source: MediaSource) -> Self {
        Self {
            url: source.url,
            label: source.label,
            headers: source.headers,
            format: source.format.map(MediaFormat::from),
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ResolvedMedia {
    pub url: String,
    pub label: Option<String>,
    pub headers: BTreeMap<String, String>,
    pub format: MediaFormat,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum MediaFormat {
    Hls,
    Dash,
    Mp4,
    Webm,
    Unknown,
}

/// What a [`MediaReference`] is, as far as the app can tell without asking a
/// provider resolver.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum MediaSourceKind {
    /// A stream the player can open as is.
    Direct(MediaFormat),
    /// Anything else: a page that a resolver has to turn into a stream.
    Embed,
}

#[derive(Debug, Error, PartialEq, Eq)]
pub enum MediaResolveError {
    #[error("invalid media URL: {0}")]
    InvalidUrl(String),
    #[error("unsupported media provider: {0}")]
    UnsupportedProvider(String),
    #[error("media request failed: {0}")]
    Request(String),
    #[error("could not find a playable source in the embed page")]
    StreamNotFound,
}

impl From<StreamFormat> for MediaFormat {
    fn from(format: StreamFormat) -> Self {
        match format {
            StreamFormat::Hls => Self::Hls,
            StreamFormat::Dash => Self::Dash,
            StreamFormat::Mp4 => Self::Mp4,
            StreamFormat::Webm => Self::Webm,
        }
    }
}

impl MediaFormat {
    pub(crate) fn from_url(url: &Url) -> Option<Self> {
        match url.path().rsplit('.').next()?.to_ascii_lowercase().as_str() {
            "m3u8" => Some(Self::Hls),
            "mpd" => Some(Self::Dash),
            "mp4" | "m4v" => Some(Self::Mp4),
            "webm" => Some(Self::Webm),
            _ => None,
        }
    }
}

pub(crate) fn parse_http_url(value: &str) -> Result<Url, MediaResolveError> {
    let url =
        Url::parse(value).map_err(|error| MediaResolveError::InvalidUrl(error.to_string()))?;

    if !matches!(url.scheme(), "http" | "https") || url.host_str().is_none() {
        return Err(MediaResolveError::InvalidUrl(
            "only absolute HTTP(S) URLs are supported".into(),
        ));
    }

    Ok(url)
}

/// Decides whether a reference can be played as is.
///
/// The `format` an extension sets wins over the file extension, so a stream
/// such as `.../master.txt` can be handed over directly. Everything else is
/// an embed page for a resolver. Which provider owns a page is the
/// resolvers' business (`MediaResolver::supports`), not decided here.
pub fn classify(reference: &MediaReference) -> Result<MediaSourceKind, MediaResolveError> {
    let url = parse_http_url(&reference.url)?;

    let format = reference
        .format
        .filter(|format| *format != MediaFormat::Unknown)
        .or_else(|| MediaFormat::from_url(&url));

    Ok(match format {
        Some(format) => MediaSourceKind::Direct(format),
        None => MediaSourceKind::Embed,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    fn reference(url: &str) -> MediaReference {
        MediaReference {
            url: url.into(),
            label: None,
            headers: BTreeMap::new(),
            format: None,
        }
    }

    fn with_format(url: &str, format: MediaFormat) -> MediaReference {
        MediaReference {
            format: Some(format),
            ..reference(url)
        }
    }

    #[test]
    fn recognizes_direct_media_urls_even_with_query_parameters() {
        assert_eq!(
            classify(&reference("https://cdn.example/video.m3u8?token=abc")).unwrap(),
            MediaSourceKind::Direct(MediaFormat::Hls)
        );
        assert_eq!(
            classify(&reference("https://cdn.example/manifest.MPD?x=1")).unwrap(),
            MediaSourceKind::Direct(MediaFormat::Dash)
        );
        assert_eq!(
            classify(&reference("https://cdn.example/video.mp4")).unwrap(),
            MediaSourceKind::Direct(MediaFormat::Mp4)
        );
        assert_eq!(
            classify(&reference("https://cdn.example/video.webm")).unwrap(),
            MediaSourceKind::Direct(MediaFormat::Webm)
        );
    }

    #[test]
    fn a_format_hint_makes_an_extensionless_url_direct() {
        assert_eq!(
            classify(&with_format(
                "https://cdn.example/hls/abc/master.txt",
                MediaFormat::Hls
            ))
            .unwrap(),
            MediaSourceKind::Direct(MediaFormat::Hls)
        );
    }

    #[test]
    fn a_format_hint_wins_over_the_file_extension() {
        assert_eq!(
            classify(&with_format(
                "https://cdn.example/video.mp4",
                MediaFormat::Hls
            ))
            .unwrap(),
            MediaSourceKind::Direct(MediaFormat::Hls)
        );
    }

    #[test]
    fn an_unknown_format_hint_is_ignored() {
        assert_eq!(
            classify(&with_format(
                "https://x.example/embed/1",
                MediaFormat::Unknown
            ))
            .unwrap(),
            MediaSourceKind::Embed
        );
        assert_eq!(
            classify(&with_format(
                "https://cdn.example/video.mp4",
                MediaFormat::Unknown
            ))
            .unwrap(),
            MediaSourceKind::Direct(MediaFormat::Mp4)
        );
    }

    #[test]
    fn pages_without_a_stream_hint_are_embeds_whatever_the_host() {
        for url in [
            "https://odvidhide.com/embed/wuhkg6zm68dr",
            "https://mega.nz/embed/UUoUUAiA#key",
            "https://notodvidhide.com/embed/id",
            "https://desustream.net/other/path",
        ] {
            assert_eq!(
                classify(&reference(url)).unwrap(),
                MediaSourceKind::Embed,
                "{url}"
            );
        }
    }

    #[test]
    fn rejects_non_http_urls() {
        assert!(classify(&reference("file:///tmp/video.mp4")).is_err());
        assert!(classify(&reference("javascript:alert(1)")).is_err());
        assert!(classify(&reference("not a url")).is_err());
        assert!(classify(&with_format("file:///tmp/video.mp4", MediaFormat::Mp4)).is_err());
    }

    #[test]
    fn keeps_reference_metadata_when_converted() {
        let source = MediaSource {
            url: "https://odvidhide.com/embed/id".into(),
            label: Some("Vidhide 360p".into()),
            headers: BTreeMap::from([("referer".into(), "https://example.com/episode".into())]),
            format: Some(StreamFormat::Hls),
        };

        let reference = MediaReference::from(source);
        assert_eq!(reference.label.as_deref(), Some("Vidhide 360p"));
        assert_eq!(
            reference.headers.get("referer").map(String::as_str),
            Some("https://example.com/episode")
        );
        assert_eq!(reference.format, Some(MediaFormat::Hls));
    }
}
