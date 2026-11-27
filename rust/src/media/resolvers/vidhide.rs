//! Vidhide embed-page extraction.

use std::{
    collections::{BTreeMap, HashMap},
    future::Future,
    pin::Pin,
};

use regex::Regex;
use reqwest::{
    header::{HeaderMap, HeaderName, HeaderValue, USER_AGENT},
    Client, Url,
};

use crate::media::{
    MediaFormat, MediaReference, MediaResolveError, MediaResolver, ResolvedMedia,
    parse_http_url,
};

const DEFAULT_USER_AGENT: &str = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36";

/// Resolver for Vidhide embed pages.
pub struct VidhideResolver {
    client: Client,
}

impl VidhideResolver {
    pub fn new(client: Client) -> Self {
        Self { client }
    }

    async fn resolve_inner(
        &self,
        reference: &MediaReference,
    ) -> Result<ResolvedMedia, MediaResolveError> {
        let page_url = parse_http_url(&reference.url)?;
        let headers = request_headers(&reference.headers)?;

        let response = self
            .client
            .get(page_url)
            .headers(headers)
            .send()
            .await
            .map_err(|error| MediaResolveError::Request(error.to_string()))?
            .error_for_status()
            .map_err(|error| MediaResolveError::Request(error.to_string()))?;

        let final_page_url = response.url().clone();
        let html = response
            .text()
            .await
            .map_err(|error| MediaResolveError::Request(error.to_string()))?;
        let stream_url = extract_vidhide_stream(&html, &final_page_url)
            .ok_or(MediaResolveError::StreamNotFound)?;

        let format = MediaFormat::from_url(&stream_url).unwrap_or(MediaFormat::Unknown);

        // Do not blindly forward extension cookies or authorization headers to
        // a potentially different CDN origin.
        let mut playback_headers = BTreeMap::new();
        set_header(&mut playback_headers, "referer", final_page_url.as_str());
        set_header(
            &mut playback_headers,
            "origin",
            &final_page_url.origin().ascii_serialization(),
        );
        set_header(&mut playback_headers, "user-agent", DEFAULT_USER_AGENT);

        Ok(ResolvedMedia {
            url: stream_url.to_string(),
            label: reference.label.clone(),
            headers: playback_headers,
            format,
        })
    }
}

impl MediaResolver for VidhideResolver {
    fn name(&self) -> &'static str {
        "vidhide"
    }

    fn supports(&self, url: &Url) -> bool {
        let host = url.host_str().unwrap_or_default().to_ascii_lowercase();
        host == "odvidhide.com" || host.ends_with(".odvidhide.com")
    }

    fn resolve<'a>(
        &'a self,
        reference: &'a MediaReference,
    ) -> Pin<Box<dyn Future<Output = Result<ResolvedMedia, MediaResolveError>> + Send + 'a>> {
        Box::pin(self.resolve_inner(reference))
    }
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
        headers.insert(
            USER_AGENT,
            HeaderValue::from_static(DEFAULT_USER_AGENT),
        );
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

        if let Some(url) = find_stream_in_text(script).and_then(|value| resolve_url(page_url, &value)) {
            return Some(url);
        }

        if let Some(unpacked) = unpack_packer_script(script) {
            if let Some(url) =
                find_stream_in_text(&unpacked).and_then(|value| resolve_url(page_url, &value))
            {
                return Some(url);
            }
        }
    }

    find_stream_in_text(html).and_then(|value| resolve_url(page_url, &value))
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
    )
    .ok()?;
    let double = Regex::new(
        r#"(?s)\}\s*\(\s*"(?P<p>.*?)"\s*,\s*(?P<radix>\d+)\s*,\s*(?P<count>\d+)\s*,\s*"(?P<words>.*?)"\s*\.split\(\s*"\|"\s*\)"#,
    )
    .ok()?;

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

    Some(
        token_regex
            .replace_all(payload, |captures: &regex::Captures<'_>| {
                let token = captures
                    .get(0)
                    .map(|value| value.as_str())
                    .unwrap_or_default();

                dictionary
                    .get(token)
                    .cloned()
                    .unwrap_or_else(|| token.to_string())
            })
            .into_owned(),
    )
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

    fn base_url() -> Url {
        Url::parse("https://odvidhide.com/embed/id").unwrap()
    }

    #[test]
    fn identifies_vidhide_hosts_without_matching_lookalikes() {
        let resolver = VidhideResolver::new(Client::new());

        assert!(resolver.supports(&base_url()));
        assert!(!resolver.supports(&Url::parse("https://notodvidhide.com/embed/id").unwrap()));
    }

    #[test]
    fn extracts_hls_url_from_plain_player_configuration() {
        let html = r#"<script>var player = { "hls4": "//cdn.example/video.m3u8?token=1" };</script>"#;

        assert_eq!(
            extract_vidhide_stream(html, &base_url()).unwrap().as_str(),
            "https://cdn.example/video.m3u8?token=1"
        );
    }

    #[test]
    fn extracts_relative_hls_url() {
        let html = r#"<script>var player = { hls3: "/stream/index.m3u8" };</script>"#;

        assert_eq!(
            extract_vidhide_stream(html, &base_url()).unwrap().as_str(),
            "https://odvidhide.com/stream/index.m3u8"
        );
    }

    #[test]
    fn unpacks_classic_packer_payload_without_panicking_on_short_dictionary() {
        let script = r#"eval(function(p,a,c,k,e,d){return p}('0 1 2',10,3,'hls4|file'.split('|'),0,{}))"#;

        assert_eq!(unpack_packer_script(script).unwrap(), "hls4 file 2");
    }

    #[test]
    fn rejects_non_http_stream_targets() {
        let base = base_url();

        assert!(resolve_url(&base, "javascript:alert(1)").is_none());
        assert!(resolve_url(&base, "data:text/plain,hello").is_none());
    }
}
