//! The online extension catalog: listing what can be installed, and
//! downloading a package safely.
//!
//! The catalog is a JSON file (`catalog/catalog.json` in the
//! `kyounime_extensions` repository). Each entry names a package URL and the
//! SHA-256 of the exact zip. A download is accepted only if it is within the
//! size limit and matches that checksum, so the host serving the file is not
//! trusted: the catalog is.
//!
//! All networking lives here (not in Dart) so TLS, limits and verification are
//! the same on every platform and cannot be skipped by the UI.

use std::collections::{BTreeSet, HashMap};
use std::time::Duration;

use reqwest::redirect::Policy;
use reqwest::{Client, Url};
use serde::Deserialize;
use sha2::{Digest, Sha256};

use crate::extension::api::http::bundled_roots;
use crate::extension::error::{Error, Result};
use crate::extension::manifest::{Capability, ContentType, SUPPORTED_API_VERSION, is_valid_id};
use crate::extension::package::MAX_PACKAGE_BYTES;

/// Where the official catalog lives.
pub const DEFAULT_CATALOG_URL: &str =
    "https://raw.githubusercontent.com/arsa0x/kyounime_extensions/main/catalog/catalog.json";

const SUPPORTED_SCHEMA_VERSION: u64 = 1;
const MAX_CATALOG_BYTES: usize = 1024 * 1024;
const MAX_REDIRECTS: usize = 5;
const CATALOG_TIMEOUT: Duration = Duration::from_secs(15);
const DOWNLOAD_TIMEOUT: Duration = Duration::from_secs(120);
const CONNECT_TIMEOUT: Duration = Duration::from_secs(10);

/// An extension that can be installed from the catalog.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct CatalogEntry {
    pub id: String,
    pub name: String,
    pub version: String,
    pub description: String,
    pub api_version: u32,
    pub content_types: Vec<ContentType>,
    pub capabilities: Vec<Capability>,
    pub icon: Option<String>,
    pub homepage: Option<String>,
    pub maintainers: Vec<String>,
    pub package_url: String,
    /// Lowercase hexadecimal SHA-256 of the zip.
    pub sha256: String,
}

impl CatalogEntry {
    /// Whether this app can run the extension.
    pub fn is_compatible(&self) -> bool {
        self.api_version == SUPPORTED_API_VERSION
    }

    /// Whether installing this entry would be an upgrade over `installed`.
    pub fn is_update_for(&self, installed: &str) -> bool {
        is_newer(&self.version, installed)
    }
}

/// The parsed catalog.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Catalog {
    pub entries: Vec<CatalogEntry>,
    /// Entries that were ignored because they are malformed or use values
    /// this version does not understand. One bad entry never hides the rest.
    pub skipped: usize,
}

impl Catalog {
    pub fn parse(bytes: &[u8]) -> Result<Self> {
        let fail = |message: String| Error::Catalog(message);

        let value: serde_json::Value = serde_json::from_slice(bytes)
            .map_err(|error| fail(format!("not valid JSON: {error}")))?;

        let schema = value.get("schema_version").and_then(|v| v.as_u64());

        if schema != Some(SUPPORTED_SCHEMA_VERSION) {
            return Err(fail(format!(
                "unsupported schema_version {}; update the app",
                schema.map_or("(missing)".to_string(), |v| v.to_string())
            )));
        }

        let raw_entries = value
            .get("extensions")
            .and_then(|v| v.as_array())
            .ok_or_else(|| fail("`extensions` must be an array".into()))?;

        let mut entries = Vec::new();
        let mut skipped = 0;
        let mut seen = BTreeSet::new();

        for raw in raw_entries {
            match serde_json::from_value::<RawEntry>(raw.clone())
                .ok()
                .and_then(RawEntry::validate)
            {
                // The first entry for an id wins; duplicates are a catalog bug.
                Some(entry) if seen.insert(entry.id.clone()) => entries.push(entry),
                _ => skipped += 1,
            }
        }

        entries.sort_by(|a, b| {
            a.name
                .to_lowercase()
                .cmp(&b.name.to_lowercase())
                .then_with(|| a.id.cmp(&b.id))
        });

        Ok(Self { entries, skipped })
    }

    pub fn find(&self, id: &str) -> Option<&CatalogEntry> {
        self.entries.iter().find(|entry| entry.id == id)
    }
}

#[derive(Deserialize)]
struct RawEntry {
    id: String,
    name: String,
    version: String,
    description: String,
    api_version: u32,
    content_types: Vec<String>,
    capabilities: Vec<String>,
    #[serde(default)]
    icon: Option<String>,
    /// Extensible presentation assets published by newer extension catalogs.
    #[serde(default)]
    assets: HashMap<String, RawAsset>,
    #[serde(default)]
    homepage: Option<String>,
    #[serde(default)]
    maintainers: Vec<String>,
    package: RawPackage,
}

#[derive(Deserialize)]
struct RawAsset {
    url: Option<String>,
    format: Option<String>,
}

#[derive(Deserialize)]
struct RawPackage {
    url: String,
    sha256: String,
}

impl RawEntry {
    fn validate(self) -> Option<CatalogEntry> {
        let content_types: Vec<ContentType> = self
            .content_types
            .iter()
            .filter_map(|name| serde_json::from_value(name.clone().into()).ok())
            .collect();
        // Capabilities a newer app might add are dropped, not fatal.
        let capabilities: Vec<Capability> = self
            .capabilities
            .iter()
            .filter_map(|name| serde_json::from_value(name.clone().into()).ok())
            .collect();

        let url = Url::parse(&self.package.url).ok()?;
        let sha256 = self.package.sha256;

        let valid = is_valid_id(&self.id)
            && (1..=100).contains(&self.name.chars().count())
            && (1..=32).contains(&self.version.chars().count())
            && !self.description.is_empty()
            && !content_types.is_empty()
            && url_allowed(&url)
            && sha256.len() == 64
            && sha256
                .bytes()
                .all(|b| matches!(b, b'0'..=b'9' | b'a'..=b'f'));

        valid.then(|| CatalogEntry {
            id: self.id,
            name: self.name,
            version: self.version,
            description: self.description.chars().take(300).collect(),
            api_version: self.api_version,
            content_types,
            capabilities,
            // Prefer the packaged asset URL, while retaining support for
            // catalogs published with the legacy top-level icon field.
            icon: self
                .assets
                .get("icon")
                .filter(|asset| matches!(asset.format.as_deref(), Some("png" | "webp")))
                .and_then(|asset| asset.url.as_deref())
                .filter(|url| https_url(url))
                .map(str::to_owned)
                .or_else(|| self.icon.filter(|url| https_url(url))),
            homepage: self.homepage.filter(|url| https_url(url)),
            maintainers: self.maintainers,
            package_url: self.package.url,
            sha256,
        })
    }
}

fn https_url(text: &str) -> bool {
    Url::parse(text).is_ok_and(|url| url.scheme() == "https")
}

/// HTTPS only. Plain HTTP is accepted solely for loopback addresses, which
/// keeps tests and local development possible without allowing downgrades.
fn url_allowed(url: &Url) -> bool {
    match url.scheme() {
        "https" => true,
        "http" => matches!(
            url.host_str(),
            Some("localhost" | "127.0.0.1" | "[::1]" | "::1")
        ),
        _ => false,
    }
}

/// `a.b.c` numeric comparison. If either side is not plain numeric dotted
/// text, any difference counts as newer (the catalog is the source of truth).
pub fn is_newer(candidate: &str, installed: &str) -> bool {
    fn parse(text: &str) -> Option<Vec<u64>> {
        text.split('.').map(|part| part.parse().ok()).collect()
    }

    match (parse(candidate), parse(installed)) {
        (Some(candidate), Some(installed)) => candidate > installed,
        _ => candidate != installed,
    }
}

/// Fetches the catalog and downloads packages.
#[derive(Clone)]
pub struct CatalogClient {
    client: Client,
    catalog_url: Url,
}

impl CatalogClient {
    /// `catalog_url` defaults to [`DEFAULT_CATALOG_URL`].
    pub fn new(catalog_url: Option<&str>) -> Result<Self> {
        let catalog_url = Url::parse(catalog_url.unwrap_or(DEFAULT_CATALOG_URL))
            .map_err(|error| Error::Catalog(format!("bad catalog URL: {error}")))?;

        if !url_allowed(&catalog_url) {
            return Err(Error::Catalog("the catalog URL must use https".into()));
        }

        let redirects = Policy::custom(|attempt| {
            if attempt.previous().len() >= MAX_REDIRECTS {
                attempt.error("too many redirects")
            } else if url_allowed(attempt.url()) {
                attempt.follow()
            } else {
                attempt.error("redirect to a non-https address")
            }
        });

        let client = Client::builder()
            .user_agent(concat!("kyounime/", env!("CARGO_PKG_VERSION")))
            .connect_timeout(CONNECT_TIMEOUT)
            .redirect(redirects)
            .tls_certs_only(bundled_roots())
            .build()
            .map_err(|error| Error::Network(error.to_string()))?;

        Ok(Self {
            client,
            catalog_url,
        })
    }

    pub async fn fetch(&self) -> Result<Catalog> {
        let bytes = self
            .get(self.catalog_url.clone(), MAX_CATALOG_BYTES, CATALOG_TIMEOUT)
            .await?;

        Catalog::parse(&bytes)
    }

    /// Downloads `entry`'s zip and verifies its size limit and SHA-256.
    pub async fn download(&self, entry: &CatalogEntry) -> Result<Vec<u8>> {
        let url = Url::parse(&entry.package_url)
            .map_err(|error| Error::Catalog(format!("bad package URL: {error}")))?;

        let bytes = self.get(url, MAX_PACKAGE_BYTES, DOWNLOAD_TIMEOUT).await?;

        if sha256_hex(&bytes) != entry.sha256 {
            return Err(Error::ChecksumMismatch);
        }

        Ok(bytes)
    }

    async fn get(&self, url: Url, limit: usize, timeout: Duration) -> Result<Vec<u8>> {
        let network = |error: reqwest::Error| Error::Network(describe(&error));

        let mut response = self
            .client
            .get(url)
            .timeout(timeout)
            .send()
            .await
            .map_err(network)?;

        if !response.status().is_success() {
            return Err(Error::Network(format!("HTTP {}", response.status())));
        }

        let too_large = || Error::Network(format!("response is larger than {limit} bytes"));

        if response
            .content_length()
            .is_some_and(|len| len > limit as u64)
        {
            return Err(too_large());
        }

        let mut body = Vec::new();

        while let Some(chunk) = response.chunk().await.map_err(network)? {
            if body.len() + chunk.len() > limit {
                return Err(too_large());
            }

            body.extend_from_slice(&chunk);
        }

        Ok(body)
    }
}

/// The error plus its causes; reqwest hides the useful part (TLS, DNS, the
/// redirect refusal) in `source()`.
fn describe(error: &reqwest::Error) -> String {
    use std::error::Error as _;

    let mut text = error.to_string();
    let mut source = error.source();

    while let Some(cause) = source {
        text.push_str(": ");
        text.push_str(&cause.to_string());
        source = cause.source();
    }

    text
}

pub fn sha256_hex(bytes: &[u8]) -> String {
    Sha256::digest(bytes)
        .iter()
        .map(|byte| format!("{byte:02x}"))
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    const HASH: &str = "df95ec808e327382e8ca5d29dfb0cd67448afbf2301f00ef179141c44a5ae3b0";

    fn entry(overrides: &[(&str, serde_json::Value)]) -> serde_json::Value {
        let mut value = serde_json::json!({
            "id": "otakudesu", "name": "Otakudesu", "version": "1.0.0",
            "description": "Anime provider.", "api_version": 1,
            "content_types": ["anime"], "capabilities": ["ongoing", "search"],
            "icon": null, "homepage": "https://otakudesu.blog", "maintainers": ["arsa0x"],
            "package": { "url": "https://example.com/o.zip", "sha256": HASH }
        });

        for (key, new) in overrides {
            value[*key] = new.clone();
        }

        value
    }

    fn catalog(entries: Vec<serde_json::Value>) -> Vec<u8> {
        serde_json::to_vec(&serde_json::json!({ "schema_version": 1, "extensions": entries }))
            .unwrap()
    }

    #[test]
    fn parses_the_published_shape() {
        let parsed = Catalog::parse(&catalog(vec![entry(&[])])).unwrap();
        let found = parsed.find("otakudesu").unwrap();

        assert_eq!(parsed.skipped, 0);
        assert_eq!(found.name, "Otakudesu");
        assert_eq!(found.content_types, [ContentType::Anime]);
        assert_eq!(
            found.capabilities,
            [Capability::Ongoing, Capability::Search]
        );
        assert_eq!(found.homepage.as_deref(), Some("https://otakudesu.blog"));
        assert_eq!(found.icon, None);
        assert!(found.is_compatible());
    }

    #[test]
    fn reads_the_icon_from_the_extensible_assets_map() {
        let parsed = Catalog::parse(&catalog(vec![entry(&[(
            "assets",
            serde_json::json!({
                "icon": {
                    "url": "https://cdn.example/icon.webp",
                    "format": "webp"
                },
                "banner": {
                    "url": "https://cdn.example/banner.png",
                    "format": "png"
                }
            }),
        )])]))
        .unwrap();

        assert_eq!(
            parsed.entries[0].icon.as_deref(),
            Some("https://cdn.example/icon.webp")
        );
    }

    #[test]
    fn invalid_asset_icon_falls_back_to_the_legacy_icon() {
        let parsed = Catalog::parse(&catalog(vec![entry(&[
            ("icon", "https://legacy.example/icon.png".into()),
            (
                "assets",
                serde_json::json!({
                    "icon": {
                        "url": "http://insecure.example/icon.png",
                        "format": "png"
                    }
                }),
            ),
        ])]))
        .unwrap();

        assert_eq!(
            parsed.entries[0].icon.as_deref(),
            Some("https://legacy.example/icon.png")
        );
    }

    #[test]
    fn rejects_unknown_schema_versions_and_bad_documents() {
        for bytes in [
            br#"{"schema_version":2,"extensions":[]}"#.as_slice(),
            br#"{"extensions":[]}"#,
            br#"{"schema_version":1}"#,
            br#"[]"#,
            b"not json",
        ] {
            assert!(
                matches!(Catalog::parse(bytes), Err(Error::Catalog(_))),
                "{bytes:?}"
            );
        }
    }

    #[test]
    fn one_bad_entry_does_not_hide_the_others() {
        let good = entry(&[]);
        let bad_entries = vec![
            entry(&[("id", "Bad Id".into())]),
            entry(&[("version", "".into())]),
            entry(&[("content_types", serde_json::json!(["video"]))]),
            entry(&[(
                "package",
                serde_json::json!({ "url": "http://example.com/o.zip", "sha256": HASH }),
            )]),
            entry(&[(
                "package",
                serde_json::json!({ "url": "https://example.com/o.zip", "sha256": "ABC" }),
            )]),
            entry(&[(
                "package",
                serde_json::json!({ "url": "ftp://example.com/o.zip", "sha256": HASH }),
            )]),
            serde_json::json!({ "id": "partial" }),
            good.clone(), // duplicate id
        ];

        let mut all = vec![good];
        all.extend(bad_entries);

        let parsed = Catalog::parse(&catalog(all)).unwrap();

        assert_eq!(parsed.entries.len(), 1);
        assert_eq!(parsed.skipped, 8);
    }

    #[test]
    fn newer_capabilities_and_non_https_links_are_dropped_not_fatal() {
        let parsed = Catalog::parse(&catalog(vec![entry(&[
            (
                "capabilities",
                serde_json::json!(["search", "from-the-future"]),
            ),
            ("icon", "http://insecure.example/i.png".into()),
        ])]))
        .unwrap();

        assert_eq!(parsed.entries[0].capabilities, [Capability::Search]);
        assert_eq!(parsed.entries[0].icon, None);
    }

    #[test]
    fn incompatible_api_versions_are_listed_but_flagged() {
        let parsed = Catalog::parse(&catalog(vec![entry(&[("api_version", 9.into())])])).unwrap();

        assert!(!parsed.entries[0].is_compatible());
    }

    #[test]
    fn entries_are_sorted_by_name() {
        let parsed = Catalog::parse(&catalog(vec![
            entry(&[("id", "b".into()), ("name", "zeta".into())]),
            entry(&[("id", "a".into()), ("name", "Alpha".into())]),
        ]))
        .unwrap();

        let ids: Vec<_> = parsed.entries.iter().map(|e| e.id.as_str()).collect();
        assert_eq!(ids, ["a", "b"]);
    }

    #[test]
    fn version_comparison() {
        assert!(is_newer("1.0.1", "1.0.0"));
        assert!(is_newer("1.10.0", "1.9.0"), "numeric, not textual");
        assert!(is_newer("2.0.0", "1.99.99"));
        assert!(!is_newer("1.0.0", "1.0.0"));
        assert!(!is_newer("1.0.0", "1.0.1"), "never a downgrade");
        assert!(
            is_newer("1.0.0", "nightly"),
            "unparseable: differing counts as an update"
        );
        assert!(!is_newer("nightly", "nightly"));
    }

    #[test]
    fn sha256_matches_a_known_digest() {
        assert_eq!(
            sha256_hex(b"abc"),
            "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        );
    }

    #[test]
    fn the_catalog_url_must_be_https_unless_loopback() {
        assert!(CatalogClient::new(None).is_ok());
        assert!(CatalogClient::new(Some("http://127.0.0.1:1/c.json")).is_ok());
        assert!(CatalogClient::new(Some("http://example.com/c.json")).is_err());
        assert!(CatalogClient::new(Some("file:///etc/passwd")).is_err());
        assert!(CatalogClient::new(Some("nonsense")).is_err());
    }
}
