//! The `manifest.json` that ships with every extension.
//!
//! ```json
//! {
//!   "id": "otakudesu",
//!   "name": "Otakudesu",
//!   "version": "1.0.0",
//!   "api_version": 1,
//!   "content_types": ["anime"],
//!   "entry": "index.js",
//!   "capabilities": ["ongoing", "search", "details", "media"],
//!   "allowed_origins": ["https://otakudesu.example"]
//! }
//! ```
//!
//! The manifest is a *declaration*: the host checks that every declared
//! capability is really exported by the script, and refuses to call anything
//! that was not declared.

use std::collections::BTreeSet;
use std::fmt;

use serde::{Deserialize, Serialize};

use crate::extension::{
    error::{Error, Result},
    image_headers::{ImageHeaders, host_matches, normalize_host},
};

/// The only manifest/script contract version this host understands.
pub const SUPPORTED_API_VERSION: u32 = 1;

const MAX_ID_LEN: usize = 64;
const MAX_NAME_LEN: usize = 100;
const MAX_VERSION_LEN: usize = 32;
const MAX_ORIGINS: usize = 16;
const MAX_RESOLVE_HOSTS: usize = 16;

/// Something an extension can do. An unknown string in a manifest fails
/// deserialization, so an extension built for a newer host is rejected
/// instead of half-working.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, PartialOrd, Ord, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Capability {
    /// Currently airing anime or recently updated manga.
    Ongoing,
    /// Finished anime series or completed manga titles.
    Complete,
    /// Popular or currently trending anime and manga.
    Trending,
    /// Querying anime or manga titles using keywords.
    Search,
    /// Listing genres/categories that can be used for genre search.
    Genres,
    /// Retrieving titles belonging to a selected genre.
    GenreSearch,
    /// Announced anime or manga scheduled for future release.
    Upcoming,
    /// One title with its metadata and its episodes (anime) or chapters (manga).
    Details,
    /// Playable streams (anime) or page images (manga) of one episode or chapter.
    Media,
    /// Turns an embed page of a provider the extension claims (see
    /// `resolve_hosts`) into a playable stream.
    Resolve,
}

impl Capability {
    /// The function the script must export for this capability.
    pub fn export_name(self) -> &'static str {
        match self {
            Self::Ongoing => "ongoing",
            Self::Complete => "complete",
            Self::Trending => "trending",
            Self::Upcoming => "upcoming",
            Self::Search => "search",
            Self::Genres => "genres",
            Self::GenreSearch => "genre_search",
            Self::Details => "details",
            Self::Media => "media",
            Self::Resolve => "resolve",
        }
    }
}

impl fmt::Display for Capability {
    fn fmt(&self, formatter: &mut fmt::Formatter<'_>) -> fmt::Result {
        formatter.write_str(self.export_name())
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, PartialOrd, Ord, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ContentType {
    Anime,
    Manga,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct Manifest {
    /// Unique and stable. It is also the folder name, so it is restricted to
    /// `[a-z0-9._-]` and must start with a letter or digit.
    pub id: String,
    pub name: String,
    pub version: String,
    pub api_version: u32,
    pub content_types: Vec<ContentType>,

    /// The script, relative to the extension folder.
    #[serde(default = "default_entry")]
    pub entry: String,

    pub capabilities: BTreeSet<Capability>,

    /// Origins the script may talk to, such as `https://example.com`. With an
    /// empty list the script has no network access at all.
    #[serde(default)]
    pub allowed_origins: Vec<String>,

    #[serde(default, skip_serializing_if = "ImageHeaders::is_empty")]
    pub image_headers: ImageHeaders,

    /// Hosts of the embed pages a `resolve` capability handles: exact hosts
    /// (`player.example.com`) or subdomain wildcards (`*.example.com`, which
    /// does not match `example.com` itself). Required with `resolve`, and only
    /// allowed with it. The script may also reach `https` origins on these
    /// hosts with `new Http(...)`, so subdomains that rotate need no entry in
    /// `allowed_origins`.
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub resolve_hosts: Vec<String>,
}

fn default_entry() -> String {
    "index.js".into()
}

/// Whether `id` is acceptable as an extension id (and therefore as a folder
/// name).
pub fn is_valid_id(id: &str) -> bool {
    let mut chars = id.chars();

    let Some(first) = chars.next() else {
        return false;
    };

    id.len() <= MAX_ID_LEN
        && (first.is_ascii_lowercase() || first.is_ascii_digit())
        && chars
            .all(|c| c.is_ascii_lowercase() || c.is_ascii_digit() || matches!(c, '.' | '_' | '-'))
        && !id.ends_with('.')
}

impl Manifest {
    /// Parse and validate a manifest.
    pub fn parse(json: &str) -> Result<Self> {
        let manifest: Self =
            serde_json::from_str(json).map_err(|e| Error::Manifest(e.to_string()))?;

        manifest.validate()?;

        Ok(manifest)
    }

    pub fn validate(&self) -> Result<()> {
        let fail = |message: String| Err(Error::Manifest(message));

        if !is_valid_id(&self.id) {
            return fail(format!(
                "id '{}' is invalid: use 1-{MAX_ID_LEN} characters of a-z, 0-9, '.', '_' or '-', \
                 starting with a letter or digit",
                self.id
            ));
        }

        if self.name.trim().is_empty() || self.name.chars().count() > MAX_NAME_LEN {
            return fail(format!("name must be 1-{MAX_NAME_LEN} characters"));
        }

        if self.version.trim().is_empty() || self.version.chars().count() > MAX_VERSION_LEN {
            return fail(format!("version must be 1-{MAX_VERSION_LEN} characters"));
        }

        if self.api_version != SUPPORTED_API_VERSION {
            return fail(format!(
                "api_version {} is not supported (this app supports {SUPPORTED_API_VERSION})",
                self.api_version
            ));
        }

        if self.content_types.is_empty() {
            return fail("content_types must not be empty".into());
        }

        let unique_content_types: BTreeSet<_> = self.content_types.iter().collect();
        if unique_content_types.len() != self.content_types.len() {
            return fail("content_types must not contain duplicates".into());
        }

        if self.capabilities.is_empty() {
            return fail("capabilities must not be empty".into());
        }

        if !is_safe_relative_path(&self.entry) {
            return fail(format!(
                "entry '{}' must be a relative path without '..'",
                self.entry
            ));
        }

        if !(self.entry.ends_with(".js") || self.entry.ends_with(".mjs")) {
            return fail(format!("entry '{}' must be a .js or .mjs file", self.entry));
        }

        if self.allowed_origins.len() > MAX_ORIGINS {
            return fail(format!(
                "at most {MAX_ORIGINS} allowed_origins are supported"
            ));
        }

        self.origins()?;

        self.resolve_host_patterns().map(|_| ())
    }

    /// `resolve_hosts` lower-cased and checked, ready for matching.
    pub fn resolve_host_patterns(&self) -> Result<Vec<String>> {
        let resolves = self.capabilities.contains(&Capability::Resolve);

        if resolves && self.resolve_hosts.is_empty() {
            return Err(Error::Manifest(
                "the resolve capability needs resolve_hosts: the hosts it handles".into(),
            ));
        }

        if !resolves && !self.resolve_hosts.is_empty() {
            return Err(Error::Manifest(
                "resolve_hosts is only allowed together with the resolve capability".into(),
            ));
        }

        if self.resolve_hosts.len() > MAX_RESOLVE_HOSTS {
            return Err(Error::Manifest(format!(
                "at most {MAX_RESOLVE_HOSTS} resolve_hosts are supported"
            )));
        }

        let mut patterns: Vec<String> = Vec::with_capacity(self.resolve_hosts.len());

        for host in &self.resolve_hosts {
            let pattern =
                normalize_host(host).map_err(|e| Error::Manifest(format!("resolve_hosts: {e}")))?;

            if patterns.contains(&pattern) {
                return Err(Error::Manifest(format!(
                    "resolve_hosts lists '{pattern}' more than once"
                )));
            }

            patterns.push(pattern);
        }

        Ok(patterns)
    }

    /// How specifically this extension claims `host` for resolving, or `None`
    /// if it does not. Higher is more specific: an exact host beats any
    /// wildcard, and a wildcard with more labels beats one with fewer.
    pub fn claims_host(&self, host: &str) -> Option<usize> {
        let host = host.to_ascii_lowercase();

        self.resolve_host_patterns()
            .ok()?
            .iter()
            .filter(|pattern| host_matches(pattern, &host))
            .map(|pattern| match pattern.strip_prefix("*.") {
                Some(domain) => domain.split('.').count(),
                None => usize::MAX,
            })
            .max()
    }

    /// `allowed_origins` normalized to the form `scheme://host[:port]`
    /// (default ports dropped), so they can be compared as strings.
    pub fn origins(&self) -> Result<Vec<String>> {
        self.allowed_origins
            .iter()
            .map(|origin| normalize_origin(origin))
            .collect()
    }
}

/// Normalize an origin, rejecting anything that is not a bare http(s) origin.
pub fn normalize_origin(origin: &str) -> Result<String> {
    let invalid = |reason: &str| Error::Manifest(format!("allowed origin '{origin}' {reason}"));

    let url = reqwest::Url::parse(origin).map_err(|_| invalid("is not a valid URL"))?;

    if !matches!(url.scheme(), "http" | "https") || url.host().is_none() {
        return Err(invalid("must be an http or https URL"));
    }

    if !url.username().is_empty() || url.password().is_some() {
        return Err(invalid("must not contain credentials"));
    }

    if url.path() != "/" || url.query().is_some() || url.fragment().is_some() {
        return Err(invalid("must not contain a path, query or fragment"));
    }

    Ok(url.origin().ascii_serialization())
}

fn is_safe_relative_path(path: &str) -> bool {
    !path.is_empty()
        && !path.starts_with('/')
        && !path.starts_with('\\')
        && !path.contains(':')
        && !path.contains('\0')
        && path
            .split(['/', '\\'])
            .all(|part| !part.is_empty() && part != "." && part != "..")
}

#[cfg(test)]
mod tests {
    use super::*;

    fn manifest(extra: &str) -> String {
        format!(
            r#"{{"id":"site","name":"Site","version":"1.0.0","api_version":1,
                "content_types":["anime"],"capabilities":["search"]{extra}}}"#
        )
    }

    #[test]
    fn parses_a_minimal_manifest() {
        let manifest = Manifest::parse(&manifest("")).unwrap();

        assert_eq!(manifest.entry, "index.js");
        assert!(manifest.allowed_origins.is_empty());
        assert!(manifest.capabilities.contains(&Capability::Search));
        assert!(!manifest.capabilities.contains(&Capability::Genres));
        assert!(!manifest.capabilities.contains(&Capability::GenreSearch));
    }

    #[test]
    fn genre_capabilities_are_optional_and_parsed_independently() {
        let genres = manifest("").replace(
            r#""capabilities":["search"]"#,
            r#""capabilities":["search","genres","genre_search"]"#,
        );
        let parsed = Manifest::parse(&genres).unwrap();
        assert!(parsed.capabilities.contains(&Capability::Search));
        assert!(parsed.capabilities.contains(&Capability::Genres));
        assert!(parsed.capabilities.contains(&Capability::GenreSearch));

        let parsed = Manifest::parse(&manifest("")).unwrap();
        assert!(!parsed.capabilities.contains(&Capability::Genres));
        assert!(!parsed.capabilities.contains(&Capability::GenreSearch));
    }

    #[test]
    fn rejects_bad_ids() {
        for id in [
            "",
            "../x",
            "A",
            "a/b",
            "a b",
            ".hidden",
            "-x",
            "x.",
            &"a".repeat(65),
        ] {
            assert!(!is_valid_id(id), "{id:?}");
        }

        for id in ["a", "otakudesu", "my-site_2.v3", "9anime"] {
            assert!(is_valid_id(id), "{id:?}");
        }
    }

    #[test]
    fn rejects_empty_or_duplicate_content_types() {
        let empty = manifest("").replace(r#""content_types":["anime"]"#, r#""content_types":[] "#);
        assert!(Manifest::parse(&empty).is_err());

        let duplicate = manifest("").replace(
            r#""content_types":["anime"]"#,
            r#""content_types":["anime","anime"]"#,
        );
        assert!(Manifest::parse(&duplicate).is_err());

        let both = manifest("").replace(
            r#""content_types":["anime"]"#,
            r#""content_types":["anime","manga"]"#,
        );
        assert!(Manifest::parse(&both).is_ok());
    }

    #[test]
    fn rejects_unknown_capabilities_and_versions() {
        let unknown = manifest("").replace("\"search\"", "\"teleport\"");
        assert!(matches!(Manifest::parse(&unknown), Err(Error::Manifest(_))));

        let future = manifest("").replace("\"api_version\":1", "\"api_version\":2");
        assert!(matches!(Manifest::parse(&future), Err(Error::Manifest(_))));

        let empty = manifest("").replace("[\"search\"]", "[]");
        assert!(matches!(Manifest::parse(&empty), Err(Error::Manifest(_))));
    }

    #[test]
    fn rejects_unsafe_entry_paths() {
        for entry in [
            "../index.js",
            "/etc/passwd.js",
            "a/../b.js",
            "C:\\x.js",
            "x.txt",
            "",
        ] {
            let json = manifest(&format!(r#","entry":{}"#, serde_json::json!(entry)));
            assert!(Manifest::parse(&json).is_err(), "{entry:?}");
        }

        let json = manifest(r#","entry":"src/main.mjs""#);
        assert!(Manifest::parse(&json).is_ok());
    }

    #[test]
    fn normalizes_origins() {
        assert_eq!(
            normalize_origin("https://Example.com:443").unwrap(),
            "https://example.com"
        );
        assert_eq!(
            normalize_origin("http://127.0.0.1:8080/").unwrap(),
            "http://127.0.0.1:8080"
        );

        for bad in [
            "example.com",
            "ftp://example.com",
            "https://example.com/api",
            "https://user:pw@example.com",
            "https://example.com/?q=1",
        ] {
            assert!(normalize_origin(bad).is_err(), "{bad:?}");
        }
    }

    fn resolver(hosts: &str) -> String {
        manifest(&format!(r#","resolve_hosts":{hosts}"#)).replace(
            r#""capabilities":["search"]"#,
            r#""capabilities":["resolve"]"#,
        )
    }

    #[test]
    fn parses_a_resolver_manifest_and_normalizes_its_hosts() {
        let parsed =
            Manifest::parse(&resolver(r#"["ODVidhide.com","*.Player.Example.com"]"#)).unwrap();

        assert!(parsed.capabilities.contains(&Capability::Resolve));
        assert_eq!(
            parsed.resolve_host_patterns().unwrap(),
            ["odvidhide.com", "*.player.example.com"]
        );
    }

    #[test]
    fn resolve_needs_hosts_and_hosts_need_resolve() {
        let without_hosts = manifest("").replace(
            r#""capabilities":["search"]"#,
            r#""capabilities":["resolve"]"#,
        );
        assert!(Manifest::parse(&without_hosts).is_err());
        assert!(Manifest::parse(&resolver("[]")).is_err());

        let hosts_without_resolve = manifest(r#","resolve_hosts":["odvidhide.com"]"#);
        assert!(Manifest::parse(&hosts_without_resolve).is_err());
    }

    #[test]
    fn rejects_bad_resolve_hosts() {
        for hosts in [
            r#"["https://odvidhide.com"]"#,
            r#"["odvidhide.com:8443"]"#,
            r#"["odvidhide.com/embed"]"#,
            r#"["*.com"]"#,
            r#"["*"]"#,
            r#"["a.*.com"]"#,
            r#"[""]"#,
            r#"["odvidhide.com","ODVIDHIDE.com"]"#,
        ] {
            assert!(Manifest::parse(&resolver(hosts)).is_err(), "{hosts}");
        }

        let many: Vec<String> = (0..=MAX_RESOLVE_HOSTS)
            .map(|index| format!("\"host{index}.example\""))
            .collect();
        assert!(Manifest::parse(&resolver(&format!("[{}]", many.join(",")))).is_err());
    }

    #[test]
    fn claims_hosts_with_the_most_specific_pattern_winning() {
        let parsed = Manifest::parse(&resolver(
            r#"["player.example.com","*.example.com","*.cdn.example.com"]"#,
        ))
        .unwrap();

        // exact beats any wildcard
        assert_eq!(parsed.claims_host("player.example.com"), Some(usize::MAX));
        // a longer wildcard beats a shorter one
        assert_eq!(parsed.claims_host("a.cdn.example.com"), Some(3));
        assert_eq!(parsed.claims_host("A.Example.COM"), Some(2));
        // a wildcard never matches its own apex, or look-alikes
        assert_eq!(parsed.claims_host("example.com"), None);
        assert_eq!(parsed.claims_host("notexample.com"), None);
        assert_eq!(parsed.claims_host("example.com.evil.test"), None);
    }
}
