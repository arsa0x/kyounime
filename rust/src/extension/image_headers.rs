//! Headers needed to load images, declared once in the extension manifest.
//!
//! The manifest is written by third parties, so rules are validated while the
//! manifest is deserialized: an `ImageHeaders` value is always valid.

use std::collections::BTreeMap;
use std::fmt;

use http::header::{HeaderName, HeaderValue};
use serde::de::{self, MapAccess, Visitor};
use serde::{Deserialize, Deserializer, Serialize};
use url::{Host, Url};

/// Headers that control connection management or message framing. They belong
/// to the HTTP client, not to an extension. Host is the sole exception: some
/// origins require an explicit value, which is validated against the URL.
const FORBIDDEN_HEADERS: &[&str] = &[
    "connection",
    "content-length",
    "expect",
    "keep-alive",
    "proxy-authorization",
    "proxy-connection",
    "te",
    "trailer",
    "transfer-encoding",
    "upgrade",
];

/// Headers to send when loading an image from one of `hosts`.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct ImageHeaderRule {
    /// Exact hosts ("img.example.com") or subdomain wildcards
    /// ("*.example.com", which does not match "example.com" itself).
    /// Internationalized domains must be written in punycode.
    pub hosts: Vec<String>,
    #[serde(deserialize_with = "deserialize_headers")]
    pub headers: std::collections::BTreeMap<String, String>,
}

/// Deserialize headers without allowing duplicate names (including names
/// that differ only by ASCII case). A plain BTreeMap deserializer would silently
/// keep the last duplicate before manifest validation can inspect it.
fn deserialize_headers<'de, D>(deserializer: D) -> Result<BTreeMap<String, String>, D::Error>
where
    D: Deserializer<'de>,
{
    struct HeadersVisitor;

    impl<'de> Visitor<'de> for HeadersVisitor {
        type Value = BTreeMap<String, String>;

        fn expecting(&self, formatter: &mut fmt::Formatter<'_>) -> fmt::Result {
            formatter.write_str("an object containing unique HTTP header names and string values")
        }

        fn visit_map<M>(self, mut map: M) -> Result<Self::Value, M::Error>
        where
            M: MapAccess<'de>,
        {
            let mut headers = BTreeMap::new();
            while let Some((name, value)) = map.next_entry::<String, String>()? {
                let parsed =
                    HeaderName::from_bytes(name.as_bytes()).map_err(de::Error::custom)?;
                let normalized = parsed.as_str().to_owned();
                if headers.insert(normalized.clone(), value).is_some() {
                    return Err(de::Error::custom(format!(
                        "duplicate HTTP header name {normalized:?}"
                    )));
                }
            }
            Ok(headers)
        }
    }

    deserializer.deserialize_map(HeadersVisitor)
}

/// Lowercases header names and rejects anything unsafe to send.
fn normalize_headers(
    headers: &BTreeMap<String, String>,
) -> Result<BTreeMap<String, String>, HeaderError> {
    let mut normalized = BTreeMap::new();
    for (name, value) in headers {
        let parsed = HeaderName::from_bytes(name.as_bytes())
            .map_err(|_| HeaderError::InvalidHeaderName(name.clone()))?;
        let key = parsed.as_str().to_owned();
        if FORBIDDEN_HEADERS.contains(&key.as_str()) {
            return Err(HeaderError::ForbiddenHeader(key));
        }
        if HeaderValue::from_str(value).is_err() {
            return Err(HeaderError::InvalidHeaderValue(key));
        }
        if normalized.insert(key.clone(), value.clone()).is_some() {
            return Err(HeaderError::DuplicateHeader(key));
        }
    }
    Ok(normalized)
}

/// Lowercases a host pattern and checks that it is a bare host, without a
/// scheme, port or path.
fn normalize_host(pattern: &str) -> Result<String, HeaderError> {
    let lower = pattern.to_ascii_lowercase();
    let invalid = || HeaderError::InvalidHost(pattern.to_owned());
    let (wildcard, host) = match lower.strip_prefix("*.") {
        Some(rest) => (true, rest),
        None => (false, lower.as_str()),
    };

    if host.contains('*') || host.starts_with('.') || host.ends_with('.') {
        return Err(invalid());
    }
    let parsed = Host::parse(host).map_err(|_| invalid())?;
    // Rejects spellings that `Url` would rewrite and therefore never match.
    if parsed.to_string() != host {
        return Err(invalid());
    }
    // A wildcard needs a domain with a dot, so "*.com" is rejected. This does
    // not know about public suffixes such as "co.id".
    if wildcard && !(matches!(parsed, Host::Domain(_)) && host.contains('.')) {
        return Err(invalid());
    }
    Ok(lower)
}

fn host_matches(pattern: &str, host: &str) -> bool {
    match pattern.strip_prefix("*.") {
        Some(domain) => host
            .strip_suffix(domain)
            .is_some_and(|prefix| prefix.ends_with('.')),
        None => host == pattern,
    }
}

/// The validated `image_headers` list of one extension.
#[derive(Debug, Clone, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(try_from = "Vec<ImageHeaderRule>", into = "Vec<ImageHeaderRule>")]
pub struct ImageHeaders(pub Vec<ImageHeaderRule>);

impl TryFrom<Vec<ImageHeaderRule>> for ImageHeaders {
    type Error = HeaderError;

    fn try_from(mut rules: Vec<ImageHeaderRule>) -> Result<Self, Self::Error> {
        for rule in &mut rules {
            if rule.hosts.is_empty() {
                return Err(HeaderError::NoHosts);
            }
            for host in &mut rule.hosts {
                *host = normalize_host(host)?;
            }
            rule.headers = normalize_headers(&rule.headers)?;
        }
        Ok(Self(rules))
    }
}

impl From<ImageHeaders> for Vec<ImageHeaderRule> {
    fn from(headers: ImageHeaders) -> Self {
        headers.0
    }
}

impl ImageHeaders {
    pub fn is_empty(&self) -> bool {
        self.0.is_empty()
    }

    /// Headers from every rule matching `url`. Later rules win.
    pub fn for_url(&self, url: &Url) -> BTreeMap<String, String> {
        let Some(host) = url.host_str() else {
            return BTreeMap::new();
        };
        self.0
            .iter()
            .filter(|rule| rule.hosts.iter().any(|p| host_matches(p, host)))
            .flat_map(|rule| rule.headers.clone())
            .collect()
    }

    /// Rule headers for `url`, with per-image `overrides` applied on top.
    pub fn resolve(
        &self,
        url: &Url,
        overrides: &BTreeMap<String, String>,
    ) -> Result<BTreeMap<String, String>, HeaderError> {
        let mut headers = self.for_url(url);
        headers.extend(normalize_headers(overrides)?);
        validate_host_header(url, &headers)?;
        Ok(headers)
    }

    /// Resolve headers for an image URL, rejecting non-http(s) URLs.
    pub fn resolve_url(
        &self,
        image_url: &str,
        overrides: &BTreeMap<String, String>,
    ) -> Result<BTreeMap<String, String>, HeaderError> {
        let url = Url::parse(image_url).map_err(|_| HeaderError::InvalidImageUrl)?;
        if !matches!(url.scheme(), "http" | "https")
            || url.host_str().is_none()
            || !url.username().is_empty()
            || url.password().is_some()
        {
            return Err(HeaderError::InvalidImageUrl);
        }
        self.resolve(&url, overrides)
    }
}

/// A manifest may override Host for compatibility with virtual-hosted image
/// servers, but it must still identify the host addressed by the image URL.
fn validate_host_header(
    url: &Url,
    headers: &BTreeMap<String, String>,
) -> Result<(), HeaderError> {
    let Some(value) = headers.get("host") else {
        return Ok(());
    };

    if value.contains('@') {
        return Err(HeaderError::HostHeaderMismatch);
    }

    let authority = value
        .parse::<http::uri::Authority>()
        .map_err(|_| HeaderError::HostHeaderMismatch)?;

    let expected_host = url.host_str().ok_or(HeaderError::InvalidImageUrl)?;
    let expected_port = url.port_or_known_default();
    let actual_port = authority.port_u16().or_else(|| match url.scheme() {
        "http" => Some(80),
        "https" => Some(443),
        _ => None,
    });

    if !authority.host().eq_ignore_ascii_case(expected_host)
        || actual_port != expected_port
    {
        return Err(HeaderError::HostHeaderMismatch);
    }

    Ok(())
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum HeaderError {
    InvalidImageUrl,
    NoHosts,
    InvalidHost(String),
    ForbiddenHeader(String),
    InvalidHeaderName(String),
    /// Holds the header name only; the value may be a secret.
    InvalidHeaderValue(String),
    DuplicateHeader(String),
    HostHeaderMismatch,
}

impl fmt::Display for HeaderError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::InvalidImageUrl => write!(f, "image URL must be a valid http(s) URL"),
            Self::NoHosts => write!(f, "an image header rule has no hosts"),
            Self::InvalidHost(host) => write!(f, "invalid host pattern {host:?}"),
            Self::ForbiddenHeader(name) => write!(f, "header {name:?} is not allowed"),
            Self::InvalidHeaderName(name) => write!(f, "invalid header name {name:?}"),
            Self::InvalidHeaderValue(name) => write!(f, "invalid value for header {name:?}"),
            Self::DuplicateHeader(name) => write!(f, "header {name:?} is set more than once"),
            Self::HostHeaderMismatch => {
                write!(f, "Host header must match the image URL authority")
            }
        }
    }
}

impl std::error::Error for HeaderError {}

#[cfg(test)]
mod tests {
    use super::*;

    fn parse(json: &str) -> Result<ImageHeaders, serde_json::Error> {
        serde_json::from_str(json)
    }

    fn url(text: &str) -> Url {
        Url::parse(text).unwrap()
    }

    fn rules() -> ImageHeaders {
        parse(
            r#"[{"hosts":["IMG.example.com","*.cdn.example.com"],
                   "headers":{"Referer":"https://example.com/"}}]"#,
        )
        .unwrap()
    }

    #[test]
    fn matches_only_declared_hosts() {
        let rules = rules();
        for ok in ["https://img.example.com/a", "https://a.cdn.example.com/a"] {
            assert_eq!(rules.for_url(&url(ok))["referer"], "https://example.com/");
        }
        for no in [
            "https://cdn.example.com/a",
            "https://evilcdn.example.com/a",
            "https://img.example.com.evil.test/a",
        ] {
            assert!(rules.for_url(&url(no)).is_empty(), "{no}");
        }
    }

    #[test]
    fn override_wins_regardless_of_case() {
        let overrides = BTreeMap::from([("REFERER".to_owned(), "https://other.test/".to_owned())]);
        let result = rules()
            .resolve(&url("https://img.example.com/a"), &overrides)
            .unwrap();
        assert_eq!(result.len(), 1);
        assert_eq!(result["referer"], "https://other.test/");
    }

    #[test]
    fn resolves_url_and_rejects_invalid_schemes() {
        let rules = rules();
        let headers = rules
            .resolve_url("https://img.example.com/cover.jpg", &BTreeMap::new())
            .unwrap();
        assert_eq!(headers.get("referer").map(String::as_str), Some("https://example.com/"));

        for invalid in ["not a url", "file:///tmp/cover.jpg", "ftp://example.com/cover.jpg"] {
            assert_eq!(
                rules.resolve_url(invalid, &BTreeMap::new()),
                Err(HeaderError::InvalidImageUrl),
                "{invalid}"
            );
        }
    }

    #[test]
    fn rejects_bad_rules() {
        for host in [
            "*",
            "*.com",
            "https://a.com",
            "a.com/x",
            "a.com:80",
            "a.*.com",
            "",
        ] {
            let json = format!(r#"[{{"hosts":["{host}"],"headers":{{}}}}]"#);
            assert!(parse(&json).is_err(), "{host}");
        }
        for headers in [
            r#"{"bad name":"x"}"#,
            r#"{"referer":"a\r\nx: y"}"#,
            r#"{"Referer":"a","referer":"b"}"#,
        ] {
            let json = format!(r#"[{{"hosts":["a.com"],"headers":{headers}}}]"#);
            assert!(parse(&json).is_err(), "{headers}");
        }
        assert!(parse(r#"[{"hosts":[],"headers":{}}]"#).is_err());
    }

    #[test]
    fn allows_matching_host_header() {
        let headers = parse(
            r#"[{"hosts":["img.example.com"],
                 "headers":{"Host":"img.example.com","Referer":"https://example.com/"}}]"#,
        )
        .unwrap();
        let resolved = headers
            .resolve_url("https://img.example.com/cover.jpg", &BTreeMap::new())
            .unwrap();
        assert_eq!(resolved.get("host").map(String::as_str), Some("img.example.com"));
    }

    #[test]
    fn rejects_host_header_that_does_not_match_url() {
        let headers = parse(
            r#"[{"hosts":["img.example.com"],
                 "headers":{"Host":"other.example.com"}}]"#,
        )
        .unwrap();
        assert_eq!(
            headers.resolve_url("https://img.example.com/cover.jpg", &BTreeMap::new()),
            Err(HeaderError::HostHeaderMismatch),
        );
    }

    #[test]
    fn manifest_field_is_optional() {
        #[derive(Deserialize)]
        struct Manifest {
            #[serde(default)]
            image_headers: ImageHeaders,
        }
        let manifest: Manifest = serde_json::from_str("{}").unwrap();
        assert!(manifest.image_headers.is_empty());
    }


}
