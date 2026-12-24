//! Everything Dart can call. Functions are `async` (they run off the UI
//! thread and return a `Future` in Dart) unless marked `sync`, which only
//! read in-memory state and return immediately.
//!
//! Call `init_extensions` once at startup, before anything else.

use std::time::Duration;

use flutter_rust_bridge::frb;

use super::types::*;
use crate::extension::error::Error;
use crate::extension::manager::SearchAllOptions;
use crate::frb_generated::StreamSink;
use crate::utils::{files, state, streaming};

/// Attach the extension id to errors that do not name one yet.
fn call_error(id: &str) -> impl FnOnce(Error) -> ExtensionError + '_ {
    move |error| ExtensionError::from(error).for_extension(id)
}

#[frb(init)]
pub fn init_app() {
    flutter_rust_bridge::setup_default_user_utils();
}

// -- setup -----------------------------------------------------------------

/// Start the extension system with default settings. Safe to call again (for
/// example after a hot restart); later calls are ignored.
///
/// `root_dir` is where extensions live, one folder each. Pass an app-private
/// directory.
pub fn init_extensions(root_dir: String) -> Result<(), ExtensionError> {
    state::initialize(ExtensionsConfig {
        root_dir,
        max_running: 4,
        idle_timeout_secs: 300,
        call_timeout_secs: 30,
    })
}

/// Like `init_extensions`, with custom limits.
pub fn init_extensions_with(config: ExtensionsConfig) -> Result<(), ExtensionError> {
    state::initialize(config)
}

// -- the list of extensions --------------------------------------------------

/// Installed extensions, sorted by name. Cheap: it only reads manifests.
#[frb(sync)]
pub fn list_extensions() -> Result<Vec<ExtensionInfo>, ExtensionError> {
    Ok(state::manager()?
        .list()
        .into_iter()
        .map(Into::into)
        .collect())
}

/// Installed extensions that can do `capability`, optionally only anime or
/// only manga sources.
#[frb(sync)]
pub fn list_extensions_supporting(
    capability: CapabilityKind,
    content_kinds: &[ContentKind],
) -> Result<Vec<ExtensionInfo>, ExtensionError> {
    Ok(state::manager()?
        .list_supporting(
            capability.into(),
            &content_kinds
                .iter()
                .copied()
                .map(Into::into)
                .collect::<Vec<_>>(),
        )
        .into_iter()
        .map(Into::into)
        .collect())
}

#[frb(sync)]
pub fn get_extension(id: String) -> Result<Option<ExtensionInfo>, ExtensionError> {
    Ok(state::manager()?.get(&id).map(Into::into))
}

/// Whether an installed extension is enabled.
#[frb(sync)]
pub fn is_extension_enabled(id: String) -> Result<bool, ExtensionError> {
    Ok(state::manager()?.is_enabled(&id))
}

/// Enable or disable an installed extension. Disabling unloads its runtime
/// immediately and prevents future capability calls.
#[frb(sync)]
pub fn set_extension_enabled(id: String, enabled: bool) -> Result<(), ExtensionError> {
    state::manager()?
        .set_enabled(&id, enabled)
        .map_err(call_error(&id))
}

/// Resolve manifest-declared headers for an image URL.
///
/// The manifest rules stay in Rust; Dart receives only the headers that match
/// this particular URL and remains responsible for downloading the image.
#[frb(sync)]
pub fn resolve_image_headers(
    extension_id: String,
    image_url: String,
) -> Result<std::collections::HashMap<String, String>, ExtensionError> {
    let manifest = state::manager()?
        .get(&extension_id)
        .ok_or_else(|| ExtensionError::from(Error::NotFound(extension_id.clone())))?;

    let headers = manifest
        .image_headers
        .resolve_url(&image_url, &std::collections::BTreeMap::new())
        .map_err(|error| {
            let kind = match &error {
                crate::extension::image_headers::HeaderError::InvalidImageUrl => {
                    ErrorKind::UnsupportedMedia
                }
                _ => ErrorKind::InvalidManifest,
            };
            ExtensionError {
                kind,
                message: error.to_string(),
                extension_id: Some(extension_id.clone()),
            }
        })?;

    Ok(headers.into_iter().collect())
}

/// Folders that could not be loaded by the last scan, and why.
#[frb(sync)]
pub fn broken_extensions() -> Result<Vec<BrokenExtensionInfo>, ExtensionError> {
    Ok(state::manager()?
        .broken()
        .into_iter()
        .map(Into::into)
        .collect())
}

// -- install and remove --------------------------------------------------------

/// Install or update an extension from the bytes of a zip file.
///
/// The package is checked and test-loaded before it replaces anything, so a
/// broken update leaves the installed version working.
pub async fn install_extension(package: Vec<u8>) -> Result<InstallResult, ExtensionError> {
    Ok(state::manager()?.install(package).await?.into())
}

/// Like `install_extension`, reading the zip from a file path (for example
/// one returned by a file picker) without copying it through Dart.
pub async fn install_extension_from_file(path: String) -> Result<InstallResult, ExtensionError> {
    let package = files::read_package(path).await?;

    Ok(state::manager()?.install(package).await?.into())
}

pub async fn uninstall_extension(id: String) -> Result<(), ExtensionError> {
    state::manager()?
        .uninstall(&id)
        .await
        .map_err(call_error(&id))
}

/// Re-read the extensions folder, for extensions copied in by hand while
/// developing. Also reloads edited scripts.
pub async fn rescan_extensions() -> Result<(), ExtensionError> {
    Ok(state::manager()?.rescan().await?)
}

// -- memory ------------------------------------------------------------------------

/// Free the memory of extensions unused for longer than the idle timeout.
/// Returns how many were freed. Call it from a timer or when the app goes to
/// the background; running extensions restart on demand.
#[frb(sync)]
pub fn evict_idle_extensions() -> Result<u32, ExtensionError> {
    Ok(state::manager()?.evict_idle() as u32)
}

/// Free every running extension (for example on a low memory warning).
#[frb(sync)]
pub fn unload_all_extensions() -> Result<(), ExtensionError> {
    state::manager()?.unload_all();
    Ok(())
}

/// How many extensions are in memory right now. Mostly for diagnostics.
#[frb(sync)]
pub fn running_extension_count() -> Result<u32, ExtensionError> {
    Ok(state::manager()?.live_count() as u32)
}

// -- using an extension ------------------------------------------------------------------

/// Titles currently airing / recently updated. Pages start at 1.
pub async fn fetch_ongoing(extension_id: String, page: u32) -> Result<ContentPage, ExtensionError> {
    let manager = state::manager()?;

    manager
        .ongoing(&extension_id, page)
        .await
        .map(Into::into)
        .map_err(call_error(&extension_id))
}

pub async fn fetch_complete(
    extension_id: String,
    page: u32,
) -> Result<ContentPage, ExtensionError> {
    let manager = state::manager()?;

    manager
        .complete(&extension_id, page)
        .await
        .map(Into::into)
        .map_err(call_error(&extension_id))
}

pub async fn fetch_trending(
    extension_id: String,
    page: u32,
) -> Result<ContentPage, ExtensionError> {
    let manager = state::manager()?;

    manager
        .trending(&extension_id, page)
        .await
        .map(Into::into)
        .map_err(call_error(&extension_id))
}

pub async fn fetch_upcoming(
    extension_id: String,
    page: u32,
) -> Result<ContentPage, ExtensionError> {
    let manager = state::manager()?;

    manager
        .upcoming(&extension_id, page)
        .await
        .map(Into::into)
        .map_err(call_error(&extension_id))
}

pub async fn search_extension(
    extension_id: String,
    query: String,
    page: u32,
) -> Result<ContentPage, ExtensionError> {
    let manager = state::manager()?;

    manager
        .search(&extension_id, &query, page)
        .await
        .map(Into::into)
        .map_err(call_error(&extension_id))
}

/// Lists genres/categories declared by a source. Unsupported sources return
/// an Unsupported error without starting their JavaScript runtime.
pub async fn fetch_genres(
    extension_id: String,
    content_kind: ContentKind,
) -> Result<Vec<Genre>, ExtensionError> {
    let manager = state::manager()?;

    manager
        .genres(&extension_id, content_kind.into())
        .await
        .map(|genres| genres.into_iter().map(Into::into).collect())
        .map_err(call_error(&extension_id))
}

/// Fetches one page of titles for a source-defined genre id.
pub async fn search_by_genre(
    extension_id: String,
    genre_id: String,
    content_kind: ContentKind,
    page: u32,
) -> Result<ContentPage, ExtensionError> {
    let manager = state::manager()?;

    manager
        .genre_search(&extension_id, &genre_id, content_kind.into(), page)
        .await
        .map(Into::into)
        .map_err(call_error(&extension_id))
}

/// `content_id` is the `id` of a `ContentSummary`.
pub async fn fetch_details(
    extension_id: String,
    content_id: String,
) -> Result<ContentDetails, ExtensionError> {
    let manager = state::manager()?;

    manager
        .details(&extension_id, &content_id)
        .await
        .map(Into::into)
        .map_err(call_error(&extension_id))
}

/// Resolve the `media` capability: streams (anime) or page images (manga)
/// for one episode or chapter. Apply each item's `headers` when loading it.
pub async fn fetch_sources(
    extension_id: String,
    content_id: String,
    episode_id: String,
) -> Result<Vec<MediaSource>, ExtensionError> {
    let manager = state::manager()?;

    manager
        .media(&extension_id, &content_id, &episode_id)
        .await
        .map(|sources| sources.into_iter().map(Into::into).collect())
        .map_err(call_error(&extension_id))
}

/// Search every installed source that can search and return each source's
/// answer as soon as it arrives, so the UI fills in progressively. A failing
/// or slow source only produces its own entry with `error` set.
///
/// Dart sees this as a `Stream<SourceSearchResult>` that completes when all
/// sources have answered; cancelling the subscription stops the remaining
/// requests.
///
/// `concurrency` (default 4) is how many websites are queried at once, and
/// `timeout_secs` (default 15) the deadline for each source.
pub async fn search_all_extensions(
    query: String,
    page: u32,
    content_kinds: &[ContentKind],
    concurrency: Option<u32>,
    timeout_secs: Option<u32>,
    sink: StreamSink<SourceSearchResult>,
) -> Result<(), ExtensionError> {
    let manager = state::manager()?;
    let defaults = SearchAllOptions::default();

    let options = SearchAllOptions {
        concurrency: concurrency.map_or(defaults.concurrency, |n| n.max(1) as usize),
        timeout: timeout_secs.map_or(defaults.timeout, |s| Duration::from_secs(s.max(1).into())),
    };

    streaming::search_all_into(
        manager,
        &query,
        page,
        content_kinds,
        options,
        move |answer| sink.add(answer).is_ok(),
    )
    .await;

    Ok(())
}
