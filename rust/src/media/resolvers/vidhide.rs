//! Vidhide embed-page extraction.

use std::{
    collections::{BTreeMap, HashMap},
    pin::Pin,
};

use regex::Regex;
use reqwest::{
    Client, Url,
    header::{HeaderMap, HeaderName, HeaderValue, USER_AGENT},
};

use crate::media::{
    MediaFormat, MediaReference, MediaResolveError, MediaResolver, ResolvedMedia,
    net::{MAX_PAGE_BYTES, describe, read_text_limited},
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
            .map_err(|error| MediaResolveError::Request(describe(&error)))?
            .error_for_status()
            .map_err(|error| MediaResolveError::Request(describe(&error)))?;

        let final_page_url = response.url().clone();
        let html = read_text_limited(response, MAX_PAGE_BYTES).await?;
        let stream_url = extract_vidhide_stream(&html, &final_page_url)
            .ok_or(MediaResolveError::StreamNotFound)?;

        let format = MediaFormat::from_url(&stream_url)
            .or_else(|| is_hls_playlist_url(&stream_url).then_some(MediaFormat::Hls))
            .unwrap_or(MediaFormat::Unknown);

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
    let mut candidates = Vec::new();

    for captures in script_regex.captures_iter(html) {
        let Some(script) = captures.get(1).map(|value| value.as_str()) else {
            continue;
        };

        candidates.extend(find_stream_candidates(script));

        for unpacked in unpack_packer_scripts(script) {
            candidates.extend(find_stream_candidates(&unpacked));
        }
    }

    candidates.extend(find_stream_candidates(html));
    candidates.sort_by_key(|(priority, _)| *priority);

    candidates
        .iter()
        .find_map(|(_, value)| resolve_url(page_url, value))
}

/// Collect every candidate while retaining the provider's hls4 -> hls3 ->
/// hls2 -> file preference across the entire embed document.
fn find_stream_candidates(text: &str) -> Vec<(usize, String)> {
    let mut candidates = Vec::new();

    for (priority, key) in ["hls4", "hls3", "hls2", "file"].into_iter().enumerate() {
        let pattern = format!(
            r#"(?is)["']?{}["']?\s*:\s*["']([^"']+)["']"#,
            regex::escape(key)
        );
        let Ok(regex) = Regex::new(&pattern) else {
            continue;
        };

        for captures in regex.captures_iter(text) {
            let Some(value) = captures.get(1).map(|value| value.as_str().trim()) else {
                continue;
            };

            if value.is_empty() {
                continue;
            }

            if key == "file"
                && !value.to_ascii_lowercase().contains(".m3u8")
                && !is_hls_text_url(value)
            {
                continue;
            }

            candidates.push((priority, value.to_string()));
        }
    }

    candidates
}

fn is_hls_text_url(value: &str) -> bool {
    let lower = value.to_ascii_lowercase();
    lower.contains("/hls") && lower.contains("master.txt")
}

fn is_hls_playlist_url(url: &Url) -> bool {
    let path = url.path().to_ascii_lowercase();
    path.contains("/hls") && path.ends_with("/master.txt")
}

/// Unpacks the common Dean Edwards Packer call shape:
/// }('payload', radix, count, 'word|list'.split('|'), ...).
fn unpack_packer_scripts(script: &str) -> Vec<String> {
    let patterns = [
        r#"(?s)\}\s*\(\s*'(?P<p>.*?)'\s*,\s*(?P<radix>\d+)\s*,\s*(?P<count>\d+)\s*,\s*'(?P<words>.*?)'\s*\.split\(\s*'\|'\s*\)"#,
        r#"(?s)\}\s*\(\s*"(?P<p>.*?)"\s*,\s*(?P<radix>\d+)\s*,\s*(?P<count>\d+)\s*,\s*"(?P<words>.*?)"\s*\.split\(\s*"\|"\s*\)"#,
    ];
    let mut unpacked = Vec::new();

    for pattern in patterns {
        let Ok(regex) = Regex::new(pattern) else {
            continue;
        };

        for captures in regex.captures_iter(script) {
            let Some(payload) = captures.name("p").map(|value| value.as_str()) else {
                continue;
            };
            let Some(radix) = captures
                .name("radix")
                .and_then(|value| value.as_str().parse::<u32>().ok())
            else {
                continue;
            };
            let Some(count) = captures
                .name("count")
                .and_then(|value| value.as_str().parse::<usize>().ok())
            else {
                continue;
            };
            let Some(words) = captures
                .name("words")
                .map(|value| value.as_str().split('|').collect::<Vec<_>>())
            else {
                continue;
            };

            if !(2..=62).contains(&radix) || count > 100_000 {
                continue;
            }

            let mut dictionary = HashMap::with_capacity(count);
            let mut valid_dictionary = true;

            for index in 0..count {
                let Some(key) = encode_base(index as u64, radix) else {
                    valid_dictionary = false;
                    break;
                };
                if let Some(value) = words.get(index).filter(|value| !value.is_empty()) {
                    dictionary.insert(key, (*value).to_string());
                }
            }

            if !valid_dictionary {
                continue;
            }

            let Ok(token_regex) = Regex::new(r"\b[0-9A-Za-z]+\b") else {
                continue;
            };
            unpacked.push(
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
            );
        }
    }

    unpacked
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
        let html =
            r#"<script>var player = { "hls4": "//cdn.example/video.m3u8?token=1" };</script>"#;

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
        let script =
            r#"eval(function(p,a,c,k,e,d){return p}('0 1 2',10,3,'hls4|file'.split('|'),0,{}))"#;

        assert_eq!(unpack_packer_scripts(script), vec!["hls4 file 2"]);
    }

    #[test]
    fn falls_back_when_preferred_hls_candidate_is_invalid() {
        let html = r#"<script>var links = {
            hls4: "javascript:alert(1)",
            hls3: "/hls/stream/master.m3u8"
        };</script>"#;

        assert_eq!(
            extract_vidhide_stream(html, &base_url()).unwrap().as_str(),
            "https://odvidhide.com/hls/stream/master.m3u8"
        );
    }

    #[test]
    fn prefers_hls4_even_when_it_appears_in_a_later_script() {
        let html = concat!(
            r#"<script>var links = { hls3: "/hls3/stream.m3u8" };</script>"#,
            r#"<script>var links = { hls4: "/hls4/stream.m3u8" };</script>"#
        );

        assert_eq!(
            extract_vidhide_stream(html, &base_url()).unwrap().as_str(),
            "https://odvidhide.com/hls4/stream.m3u8"
        );
    }

    #[test]
    fn extracts_sources_file_fallback() {
        let html = r#"<script>var player = { sources: [{ file: "https://cdn.example/video.m3u8" }] };</script>"#;

        assert_eq!(
            extract_vidhide_stream(html, &base_url()).unwrap().as_str(),
            "https://cdn.example/video.m3u8"
        );
    }

    #[test]
    fn recognizes_hls_master_txt_urls() {
        let url = Url::parse("https://cdn.example/hls3/01/123/master.txt").unwrap();
        assert!(is_hls_playlist_url(&url));
    }

    #[test]
    fn unpacks_multiple_packer_blocks() {
        let script = concat!(
            r#"eval(function(p,a,c,k,e,d){return p}('0',10,1,'hls4'.split('|'),0,{}));"#,
            r#"eval(function(p,a,c,k,e,d){return p}('0',10,1,'hls3'.split('|'),0,{}))"#
        );

        assert_eq!(unpack_packer_scripts(script), vec!["hls4", "hls3"]);
    }

    #[test]
    fn rejects_non_http_stream_targets() {
        let base = base_url();

        assert!(resolve_url(&base, "javascript:alert(1)").is_none());
        assert!(resolve_url(&base, "data:text/plain,hello").is_none());
    }
}
