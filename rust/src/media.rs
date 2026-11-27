//! Media-source classification and resolution primitives.
//!
//! Anime extensions return references to media providers. This module owns
//! the next step: identifying whether a reference is already playable or
//! needs a provider-specific resolver. Provider extraction is deliberately
//! kept out of the extension runtime.

use std::collections::BTreeMap;

use reqwest::Url;
use thiserror::Error;

use crate::extension::models::MediaSource;

/// A media reference returned by an extension.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct MediaReference {
    pub url: String,
    pub label: Option<String>,
    pub headers: BTreeMap<String, String>,
}

impl From<MediaSource> for MediaReference {
    fn from(source: MediaSource) -> Self {
        Self {
            url: source.url,
            label: source.label,
            headers: source.headers,
        }
    }
}

/// A source after a provider resolver has extracted its playable URL.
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

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum MediaProvider {
    Vidhide,
    Mega,
    Odcdn,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum MediaSourceKind {
    Direct(MediaFormat),
    Embed(MediaProvider),
    Unknown,
}

#[derive(Debug, Error, PartialEq, Eq)]
pub enum MediaResolveError {
    #[error("invalid media URL: {0}")]
    InvalidUrl(String),
}

impl MediaFormat {
    fn from_url(url: &Url) -> Option<Self> {
        match url.path().rsplit('.').next()?.to_ascii_lowercase().as_str() {
            "m3u8" => Some(Self::Hls),
            "mpd" => Some(Self::Dash),
            "mp4" | "m4v" => Some(Self::Mp4),
            "webm" => Some(Self::Webm),
            _ => None,
        }
    }
}

/// Classifies an extension-provided media reference without making a request.
///
/// This is intentionally a pure operation: provider extraction and network
/// access are performed by resolver implementations built on top of it.
pub fn classify(reference: &MediaReference) -> Result<MediaSourceKind, MediaResolveError> {
    let url = Url::parse(&reference.url)
        .map_err(|error| MediaResolveError::InvalidUrl(error.to_string()))?;

    if !matches!(url.scheme(), "http" | "https") || url.host_str().is_none() {
        return Err(MediaResolveError::InvalidUrl(
            "only absolute HTTP(S) URLs are supported".into(),
        ));
    }

    if let Some(format) = MediaFormat::from_url(&url) {
        return Ok(MediaSourceKind::Direct(format));
    }

    let host = url.host_str().unwrap_or_default().to_ascii_lowercase();

    if host == "odvidhide.com" || host.ends_with(".odvidhide.com") {
        return Ok(MediaSourceKind::Embed(MediaProvider::Vidhide));
    }

    if host == "mega.nz" || host.ends_with(".mega.nz") {
        return Ok(MediaSourceKind::Embed(MediaProvider::Mega));
    }

    if (host == "desustream.net" || host.ends_with(".desustream.net"))
        && url.path().starts_with("/dstream/odcdn/")
    {
        return Ok(MediaSourceKind::Embed(MediaProvider::Odcdn));
    }

    Ok(MediaSourceKind::Unknown)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn reference(url: &str) -> MediaReference {
        MediaReference {
            url: url.into(),
            label: None,
            headers: BTreeMap::new(),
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
    fn recognizes_the_initial_embed_providers() {
        assert_eq!(
            classify(&reference("https://odvidhide.com/embed/wuhkg6zm68dr")).unwrap(),
            MediaSourceKind::Embed(MediaProvider::Vidhide)
        );
        assert_eq!(
            classify(&reference("https://mega.nz/embed/UUoUUAiA#key")).unwrap(),
            MediaSourceKind::Embed(MediaProvider::Mega)
        );
        assert_eq!(
            classify(&reference(
                "https://desustream.net/dstream/odcdn/?id=example"
            ))
            .unwrap(),
            MediaSourceKind::Embed(MediaProvider::Odcdn)
        );
    }

    #[test]
    fn provider_matching_does_not_accept_lookalike_hosts() {
        assert_eq!(
            classify(&reference("https://notodvidhide.com/embed/id")).unwrap(),
            MediaSourceKind::Unknown
        );
        assert_eq!(
            classify(&reference("https://mega.nz.attacker.test/embed/id")).unwrap(),
            MediaSourceKind::Unknown
        );
        assert_eq!(
            classify(&reference("https://desustream.net/other/path")).unwrap(),
            MediaSourceKind::Unknown
        );
    }

    #[test]
    fn rejects_non_http_urls() {
        assert!(classify(&reference("file:///tmp/video.mp4")).is_err());
        assert!(classify(&reference("javascript:alert(1)")).is_err());
        assert!(classify(&reference("not a url")).is_err());
    }

    #[test]
    fn keeps_reference_metadata_when_converted() {
        let source = MediaSource {
            url: "https://odvidhide.com/embed/id".into(),
            label: Some("Vidhide 360p".into()),
            headers: BTreeMap::from([(
                "referer".into(),
                "https://example.com/episode".into(),
            )]),
        };

        let reference = MediaReference::from(source);

        assert_eq!(reference.label.as_deref(), Some("Vidhide 360p"));
        assert_eq!(
            reference.headers.get("referer").map(String::as_str),
            Some("https://example.com/episode")
        );
    }
}
