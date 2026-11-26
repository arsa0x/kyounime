//! Data types that cross into Dart. They are plain structs and fieldless
//! enums on purpose: flutter_rust_bridge turns them into ordinary Dart
//! classes and enums, with nothing extra to set up on the Dart side.
//!
//! Conversions from `kyounime_core` live in `crate::convert`.

use std::collections::HashMap;

/// Whether a source provides anime or manga.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ContentKind {
    Anime,
    Manga,
}

/// Something an extension can do. Check `ExtensionInfo.capabilities` before
/// showing the matching UI (a source without `Trending` has no trending tab).
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum CapabilityKind {
    /// Currently airing anime / recently updated manga.
    Ongoing,
    Trending,
    Search,
    /// One title with its metadata and its episodes (anime) or chapters (manga).
    Details,
    /// Playable streams (anime) or page images (manga) of one episode or chapter.
    Media,
}

/// An installed extension, as described by its manifest.
#[derive(Debug, Clone, PartialEq)]
pub struct ExtensionInfo {
    pub id: String,
    pub name: String,
    pub version: String,
    pub content_kinds: Vec<ContentKind>,
    pub capabilities: Vec<CapabilityKind>,
    /// Websites the extension may talk to.
    pub allowed_origins: Vec<String>,
}

/// A folder in the extensions directory that could not be loaded, with the
/// reason, so the UI can offer to delete or report it.
#[derive(Debug, Clone, PartialEq)]
pub struct BrokenExtensionInfo {
    pub folder: String,
    pub error: String,
}

#[derive(Debug, Clone, PartialEq)]
pub struct InstallResult {
    pub extension: ExtensionInfo,
    /// Set when this replaced an installed version ("updated 1.0.0 to 1.1.0").
    pub previous_version: Option<String>,
}

/// A title in a listing (ongoing, trending, search results).
#[derive(Debug, Clone, PartialEq)]
pub struct ContentSummary {
    pub id: String,
    pub title: String,
    pub cover: Option<String>,
    /// The page on the original website.
    pub url: Option<String>,
}

/// One page of a listing. Page numbers start at 1.
#[derive(Debug, Clone, PartialEq)]
pub struct ContentPage {
    pub items: Vec<ContentSummary>,
    pub has_next: bool,
}

#[derive(Debug, Clone, PartialEq)]
pub struct ContentDetails {
    pub id: String,
    pub title: String,
    pub cover: Option<String>,
    pub description: Option<String>,
    /// Free text such as "Ongoing" or "Completed"; sites do not agree.
    pub status: Option<String>,
    pub genres: Vec<String>,
    pub url: Option<String>,
    /// Episodes (anime) or chapters (manga), in display order.
    pub episodes: Vec<Episode>,
}

/// An anime episode or a manga chapter.
#[derive(Debug, Clone, PartialEq)]
pub struct Episode {
    pub id: String,
    pub title: Option<String>,
    /// Useful for sorting; may be fractional (10.5).
    pub number: Option<f64>,
    /// As shown by the site.
    pub date: Option<String>,
}

/// A playable stream (anime) or a page image (manga).
#[derive(Debug, Clone, PartialEq)]
pub struct MediaSource {
    pub url: String,
    /// For example "720p" or "Server 2".
    pub label: Option<String>,
    /// Headers the player or image loader must send, such as `referer`.
    pub headers: HashMap<String, String>,
}

/// Why a call failed. Branch on `kind`; show `message` to the user or log it.
#[derive(Debug, Clone, PartialEq)]
pub struct ExtensionError {
    pub kind: ErrorKind,
    /// Human readable and already complete (it includes the details).
    pub message: String,
    /// The extension involved, when the error is about one.
    pub extension_id: Option<String>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ErrorKind {
    /// `init_extensions` was not called yet.
    NotInitialized,
    /// No installed extension has this id.
    NotFound,
    /// The extension does not declare the requested capability.
    Unsupported,
    /// The zip is invalid, unsafe or too large.
    InvalidPackage,
    InvalidManifest,
    /// Reading or writing files failed.
    Io,
    /// The extension's script threw, rejected, or hit a resource limit. The
    /// usual cause is the website changing; the message has the script's error.
    Script,
    /// The extension did not answer in time.
    Timeout,
    /// The extension answered, but with data of the wrong shape.
    InvalidResult,
    /// The manifest promises a capability the script does not provide.
    MissingExport,
    /// The extension's runtime stopped while the call was waiting; retrying
    /// starts a fresh one.
    WorkerStopped,
}

/// One source's answer in `search_all_extensions`. Exactly one of `page` and
/// `error` is set.
#[derive(Debug, Clone, PartialEq)]
pub struct SourceSearchResult {
    pub extension_id: String,
    pub extension_name: String,
    pub page: Option<ContentPage>,
    pub error: Option<ExtensionError>,
}

/// Tuning for the extension manager. See `init_extensions_with`.
#[derive(Debug, Clone, PartialEq)]
pub struct ExtensionsConfig {
    /// Folder that holds one sub-folder per extension. Use an app-private
    /// directory (for example from `path_provider`).
    pub root_dir: String,
    /// Most extension runtimes kept in memory at once (default 4).
    pub max_running: u32,
    /// Seconds before an unused runtime is eligible for eviction (default 300).
    pub idle_timeout_secs: u32,
    /// Deadline for a single call into an extension, in seconds (default 30).
    pub call_timeout_secs: u32,
}
