//! Media-source classification and provider-specific extraction.

use std::collections::{BTreeMap, HashMap};

use regex::Regex;
use reqwest::{
    header::{HeaderMap, HeaderName, HeaderValue, USER_AGENT},
    Url,
};
use thiserror::Error;

use crate::extension::models::MediaSource;

const DEFAULT_USER_AGENT: &str = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36";

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct MediaReference {
    pub url: String,
    pub label: Option<String>,
    pub headers: BTreeMap<String, String>,
}

impl From<MediaSource> for MediaReference {
    fn from(source: MediaSource) -> Self {
        Self { url: source.url, label: source.label, headers: source.headers }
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
pub enum MediaFormat { Hls, Dash, Mp4, Webm, Unknown }

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum MediaProvider { Vidhide, Mega, Odcdn }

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
    #[error("unsupported media provider: {0}")]
    UnsupportedProvider(String),
    #[error("media request failed: {0}")]
    Request(String),
    #[error("could not find a playable source in the embed page")]
    StreamNotFound,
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

pub fn classify(reference: &MediaReference) -> Result<MediaSourceKind, MediaResolveError> {
    let url = parse_http_url(&reference.url)?;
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

/// Resolves a Vidhide embed using the HTTP/HTML/packed-JavaScript strategy
/// ported from the previous Dart extractor.
pub async fn resolve_vidhide(
    reference: &MediaReference,
) -> Result<ResolvedMedia, MediaResolveError> {
    if classify(reference)? != MediaSourceKind::Embed(MediaProvider::Vidhide) {
        return Err(MediaResolveError::UnsupportedProvider(reference.url.clone()));
    }

    let page_url = parse_http_url(&reference.url)?;
    let headers = request_headers(&reference.headers)?;
    let client = reqwest::Client::builder()
        .user_agent(DEFAULT_USER_AGENT)
        .redirect(reqwest::redirect::Policy::limited(10))
        .build()
        .map_err(|error| MediaResolveError::Request(error.to_string()))?;

    let response = client
        .get(page_url.clone())
        .headers(headers)
        .send()
        .await
        .map_err(|error| MediaResolveError::Request(error.to_string()))?
        .error_for_status()
        .map_err(|error| MediaResolveError::Request(error.to_string()))?;

    let final_page_url = response.url().clone();
    let html = response.text().await
        .map_err(|error| MediaResolveError::Request(error.to_string()))?;
    let stream_url = extract_vidhide_stream(&html, &final_page_url)
        .ok_or(MediaResolveError::StreamNotFound)?;

    let format = MediaFormat::from_url(&stream_url).unwrap_or(MediaFormat::Unknown);
    // Do not blindly forward extension cookies or authorization headers to a
    // potentially different CDN origin. The old Dart extractor also emitted
    // only these playback headers.
    let mut playback_headers = BTreeMap::new();
    set_header(&mut playback_headers, "referer", final_page_url.as_str());
    set_header(&mut playback_headers, "origin", &final_page_url.origin().ascii_serialization());
    set_header(&mut playback_headers, "user-agent", DEFAULT_USER_AGENT);

    Ok(ResolvedMedia {
        url: stream_url.to_string(),
        label: reference.label.clone(),
        headers: playback_headers,
        format,
    })
}

fn parse_http_url(value: &str) -> Result<Url, MediaResolveError> {
    let url = Url::parse(value)
        .map_err(|error| MediaResolveError::InvalidUrl(error.to_string()))?;
    if !matches!(url.scheme(), "http" | "https") || url.host_str().is_none() {
        return Err(MediaResolveError::InvalidUrl(
            "only absolute HTTP(S) URLs are supported".into(),
        ));
    }
    Ok(url)
}

fn request_headers(source: &BTreeMap<String, String>) -> Result<HeaderMap, MediaResolveError> {
    let mut headers = HeaderMap::new();
    for (name, value) in source {
        let name = HeaderName::from_bytes(name.as_bytes())
            .map_err(|error| MediaResolveError::Request(error.to_string()))?;
        let value = HeaderValue::from_bytes(value.as_bytes())
            .map_err(|error| MediaResolveError::Request(error.to_string()))?;
        headers.insert(name, value);
    }
    if !headers.contains_key(USER_AGENT) {
        headers.insert(USER_AGENT, HeaderValue::from_static(DEFAULT_USER_AGENT));
    }
    Ok(headers)
}

fn set_header(headers: &mut BTreeMap<String, String>, name: &str, value: &str) {
    headers.retain(|key, _| !key.eq_ignore_ascii_case(name));
    headers.insert(name.to_string(), value.to_string());
}

fn extract_vidhide_stream(html: &str, page_url: &Url) -> Option<Url> {
    let script_regex = Regex::new(r"(?is)<script\b[^>]*>(.*?)</script\s*>").ok()?;
    for captures in script_regex.captures_iter(html) {
        let script = captures.get(1)?.as_str();
        if let Some(url) = find_stream_in_text(script).and_then(|v| resolve_url(page_url, &v)) {
            return Some(url);
        }
        if let Some(unpacked) = unpack_packer_script(script) {
            if let Some(url) = find_stream_in_text(&unpacked).and_then(|v| resolve_url(page_url, &v)) {
                return Some(url);
            }
        }
    }
    find_stream_in_text(html).and_then(|v| resolve_url(page_url, &v))
}

fn find_stream_in_text(text: &str) -> Option<String> {
    for key in ["hls4", "hls3", "hls2", "file"] {
        let pattern = format!(
            r#"(?is)["']?{}["']?\s*:\s*["']([^"']+)["']"#,
            regex::escape(key)
        );
        let regex = Regex::new(&pattern).ok()?;
        for captures in regex.captures_iter(text) {
            let value = captures.get(1)?.as_str().trim();
            if value.is_empty() {
                continue;
            }
            if key == "file" && !value.to_ascii_lowercase().contains(".m3u8") {
                continue;
            }
            return Some(value.to_string());
        }
    }
    None
}

/// Unpacks the common Dean Edwards Packer call shape:
/// }('payload', radix, count, 'word|list'.split('|'), ...).
fn unpack_packer_script(script: &str) -> Option<String> {
    let single = Regex::new(
        r#"(?s)\}\s*\(\s*'(?P<p>.*?)'\s*,\s*(?P<radix>\d+)\s*,\s*(?P<count>\d+)\s*,\s*'(?P<words>.*?)'\s*\.split\(\s*'\|'\s*\)"#,
    ).ok()?;
    let double = Regex::new(
        r#"(?s)\}\s*\(\s*"(?P<p>.*?)"\s*,\s*(?P<radix>\d+)\s*,\s*(?P<count>\d+)\s*,\s*"(?P<words>.*?)"\s*\.split\(\s*"\|"\s*\)"#,
    ).ok()?;

    let captures = single.captures(script).or_else(|| double.captures(script))?;
    let payload = captures.name("p")?.as_str();
    let radix = captures.name("radix")?.as_str().parse::<u32>().ok()?;
    let count = captures.name("count")?.as_str().parse::<usize>().ok()?;
    let words = captures.name("words")?.as_str().split('|').collect::<Vec<_>>();
    if !(2..=62).contains(&radix) || count > 100_000 {
        return None;
    }

    let mut dictionary = HashMap::with_capacity(count);
    for index in 0..count {
        let key = encode_base(index as u64, radix)?;
        let value = words.get(index).copied().unwrap_or("");
        if !value.is_empty() {
            dictionary.insert(key, value.to_string());
        }
    }

    let token_regex = Regex::new(r"\b[0-9A-Za-z]+\b").ok()?;
    Some(token_regex.replace_all(payload, |captures: &regex::Captures<'_>| {
        let token = captures.get(0).map(|value| value.as_str()).unwrap_or_default();
        dictionary.get(token).cloned().unwrap_or_else(|| token.to_string())
    }).into_owned())
}

fn encode_base(mut value: u64, radix: u32) -> Option<String> {
    const DIGITS: &[u8] = b"0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ";
    if !(2..=62).contains(&radix) {
        return None;
    }
    if value == 0 {
        return Some("0".to_string());
    }
    let mut encoded = Vec::new();
    while value > 0 {
        let digit = (value % radix as u64) as usize;
        encoded.push(*DIGITS.get(digit)?);
        value /= radix as u64;
    }
    encoded.reverse();
    String::from_utf8(encoded).ok()
}

fn resolve_url(base: &Url, value: &str) -> Option<Url> {
    let url = base.join(value.trim()).ok()?;
    if matches!(url.scheme(), "http" | "https") && url.host_str().is_some() {
        Some(url)
    } else {
        None
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn reference(url: &str) -> MediaReference {
        MediaReference { url: url.into(), label: None, headers: BTreeMap::new() }
    }

    #[test]
    fn recognizes_direct_media_urls_even_with_query_parameters() {
        assert_eq!(classify(&reference("https://cdn.example/video.m3u8?token=abc")).unwrap(), MediaSourceKind::Direct(MediaFormat::Hls));
        assert_eq!(classify(&reference("https://cdn.example/manifest.MPD?x=1")).unwrap(), MediaSourceKind::Direct(MediaFormat::Dash));
        assert_eq!(classify(&reference("https://cdn.example/video.mp4")).unwrap(), MediaSourceKind::Direct(MediaFormat::Mp4));
        assert_eq!(classify(&reference("https://cdn.example/video.webm")).unwrap(), MediaSourceKind::Direct(MediaFormat::Webm));
    }

    #[test]
    fn recognizes_the_initial_embed_providers() {
        assert_eq!(classify(&reference("https://odvidhide.com/embed/wuhkg6zm68dr")).unwrap(), MediaSourceKind::Embed(MediaProvider::Vidhide));
        assert_eq!(classify(&reference("https://mega.nz/embed/UUoUUAiA#key")).unwrap(), MediaSourceKind::Embed(MediaProvider::Mega));
        assert_eq!(classify(&reference("https://desustream.net/dstream/odcdn/?id=example")).unwrap(), MediaSourceKind::Embed(MediaProvider::Odcdn));
    }

    #[test]
    fn provider_matching_does_not_accept_lookalike_hosts() {
        assert_eq!(classify(&reference("https://notodvidhide.com/embed/id")).unwrap(), MediaSourceKind::Unknown);
        assert_eq!(classify(&reference("https://mega.nz.attacker.test/embed/id")).unwrap(), MediaSourceKind::Unknown);
        assert_eq!(classify(&reference("https://desustream.net/other/path")).unwrap(), MediaSourceKind::Unknown);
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
            headers: BTreeMap::from([("referer".into(), "https://example.com/episode".into())]),
        };
        let reference = MediaReference::from(source);
        assert_eq!(reference.label.as_deref(), Some("Vidhide 360p"));
        assert_eq!(reference.headers.get("referer").map(String::as_str), Some("https://example.com/episode"));
    }

    #[test]
    fn extracts_hls_url_from_plain_player_configuration() {
        let html = r#"<script>var player = { "hls4": "//cdn.example/video.m3u8?token=1" };</script>"#;
        let base = Url::parse("https://odvidhide.com/embed/id").unwrap();
        assert_eq!(extract_vidhide_stream(html, &base).unwrap().as_str(), "https://cdn.example/video.m3u8?token=1");
    }

    #[test]
    fn extracts_relative_hls_url() {
        let html = r#"<script>var player = { hls3: "/stream/index.m3u8" };</script>"#;
        let base = Url::parse("https://odvidhide.com/embed/id").unwrap();
        assert_eq!(extract_vidhide_stream(html, &base).unwrap().as_str(), "https://odvidhide.com/stream/index.m3u8");
    }

    #[test]
    fn unpacks_classic_packer_payload_without_panicking_on_short_dictionary() {
        let script = r#"eval(function(p,a,c,k,e,d){return p}('0 1 2',10,3,'hls4|file'.split('|'),0,{}))"#;
        assert_eq!(unpack_packer_script(script).unwrap(), "hls4 file 2");
    }

    #[test]
    fn rejects_non_http_stream_targets() {
        let base = Url::parse("https://odvidhide.com/embed/id").unwrap();
        assert!(resolve_url(&base, "javascript:alert(1)").is_none());
        assert!(resolve_url(&base, "data:text/plain,hello").is_none());
    }
}
