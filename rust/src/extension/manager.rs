//! Installing, tracking and running extensions.
//!
//! # Layout on disk
//!
//! ```text
//! <root>/
//!   otakudesu/            one folder per extension, named after its id
//!     manifest.json
//!     index.js
//!   .staging/             scratch space for installs (wiped on startup)
//! ```
//!
//! # Two levels of state
//!
//! * The **registry** holds only manifests. It is built by scanning the
//!   folders at startup, is cheap, and is enough to draw a source list.
//! * **Live** extensions are running JavaScript runtimes. They are started on
//!   the first call, evicted least-recently-used beyond
//!   [`ManagerConfig::max_live`], and dropped after
//!   [`ManagerConfig::idle_timeout`] (see [`ExtensionManager::evict_idle`]).
//!
//! Dropping a live extension frees its memory; the next call starts it again.
//!
//! # Installing
//!
//! [`ExtensionManager::install`] extracts into a staging folder, loads the
//! script once to check it really works, and only then swaps it into place. A
//! broken package never reaches `<root>/<id>`, and a failed update leaves the
//! installed version untouched.
//!
//! Ids are validated by the manifest parser, and every API that takes an id
//! looks it up in the registry first, so an id can never be used to build a
//! path outside `<root>`.

use std::collections::{BTreeMap, BTreeSet, HashMap};
use std::fs;
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::{Arc, Mutex, MutexGuard};
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};

use serde::de::DeserializeOwned;
use serde_json::json;
use tokio::sync::Semaphore;
use tokio::task::JoinSet;

use crate::extension::catalog::CatalogClient;
use crate::extension::error::{Error, Result};
use crate::extension::manifest::{Capability, ContentType, Manifest};
use crate::extension::models::{ContentDetails, ContentSummary, MediaSource, Page};
use crate::extension::package::{MAX_MANIFEST_BYTES, Package};
use crate::extension::{Extension, Source};

const STAGING: &str = ".staging";

#[derive(Debug, Clone)]
pub struct ManagerConfig {
    /// The folder holding one sub-folder per installed extension.
    pub root: PathBuf,
    /// Most running runtimes kept at once; the least recently used is
    /// dropped beyond this.
    pub max_live: usize,
    /// How long a runtime may sit unused before [`ExtensionManager::evict_idle`]
    /// drops it.
    pub idle_timeout: Duration,
    /// Deadline for a single call into an extension.
    pub call_timeout: Duration,
}

impl ManagerConfig {
    pub fn new(root: impl Into<PathBuf>) -> Self {
        Self {
            root: root.into(),
            max_live: 4,
            idle_timeout: Duration::from_secs(5 * 60),
            call_timeout: Duration::from_secs(30),
        }
    }
}

/// A folder under the root that could not be registered, so the UI can say
/// why instead of silently hiding it.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct BrokenExtension {
    pub folder: String,
    pub error: String,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct InstallOutcome {
    pub manifest: Manifest,
    /// Set when this replaced an installed version.
    pub previous_version: Option<String>,
}

/// How [`ExtensionManager::search_all`] spreads its requests.
#[derive(Debug, Clone, Copy)]
pub struct SearchAllOptions {
    /// Sources queried at the same time. Keep this small: every source is a
    /// separate website, and a burst of requests gets people rate limited.
    pub concurrency: usize,
    /// Deadline for each source, counted from when its request starts (time
    /// spent waiting for a free slot does not count).
    pub timeout: Duration,
}

impl Default for SearchAllOptions {
    fn default() -> Self {
        Self {
            concurrency: 4,
            timeout: Duration::from_secs(15),
        }
    }
}

/// One source's answer to [`ExtensionManager::search_all`].
#[derive(Debug)]
pub struct SourceSearch {
    pub extension: Manifest,
    pub result: Result<Page<ContentSummary>>,
}

struct Live {
    extension: Arc<Extension>,
    last_used: Instant,
}

#[derive(Default)]
struct State {
    registry: BTreeMap<String, Manifest>,
    broken: Vec<BrokenExtension>,
    live: HashMap<String, Live>,
    /// Installed extensions explicitly disabled by the user.
    disabled: BTreeSet<String>,
}

struct Inner {
    config: ManagerConfig,
    state: Mutex<State>,
    /// One async lock per id, serializing start, install and uninstall of
    /// the same extension so they cannot race each other.
    locks: Mutex<HashMap<String, Arc<tokio::sync::Mutex<()>>>>,
}

/// Cheap to clone; all clones share the same state.
#[derive(Clone)]
pub struct ExtensionManager {
    inner: Arc<Inner>,
}

fn lock<T>(mutex: &Mutex<T>) -> MutexGuard<'_, T> {
    // A panic while holding the lock cannot leave this data half-updated in
    // a harmful way, so recover instead of poisoning every later call.
    mutex
        .lock()
        .unwrap_or_else(|poisoned| poisoned.into_inner())
}

fn unique(prefix: &str) -> String {
    static COUNTER: AtomicU64 = AtomicU64::new(0);

    let nanos = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_or(0, |d| d.as_nanos());

    format!(
        "{prefix}-{}-{nanos}-{}",
        std::process::id(),
        COUNTER.fetch_add(1, Ordering::Relaxed)
    )
}

async fn blocking<T: Send + 'static>(
    work: impl FnOnce() -> Result<T> + Send + 'static,
) -> Result<T> {
    tokio::task::spawn_blocking(work)
        .await
        .map_err(|e| Error::Io(format!("background task failed: {e}")))?
}

impl ExtensionManager {
    /// Create the folders if needed, clear leftovers of interrupted installs
    /// and scan for installed extensions.
    pub fn open(config: ManagerConfig) -> Result<Self> {
        fs::create_dir_all(&config.root)?;

        let staging = config.root.join(STAGING);
        let _ = fs::remove_dir_all(&staging);
        fs::create_dir_all(&staging)?;

        let (registry, broken) = scan(&config.root)?;

        Ok(Self {
            inner: Arc::new(Inner {
                config,
                state: Mutex::new(State {
                    registry,
                    broken,
                    live: HashMap::new(),
                    disabled: BTreeSet::new(),
                }),
                locks: Mutex::default(),
            }),
        })
    }

    // -- registry ----------------------------------------------------------

    /// Installed extensions, sorted by name.
    pub fn list(&self) -> Vec<Manifest> {
        let mut list: Vec<Manifest> = lock(&self.inner.state).registry.values().cloned().collect();

        list.sort_by_key(|manifest| (manifest.name.to_lowercase(), manifest.id.clone()));
        list
    }

    /// Installed extensions that declare `capability`, optionally limited
    /// to one or more content types.
    pub fn list_supporting(
        &self,
        capability: Capability,
        content_types: &[ContentType],
    ) -> Vec<Manifest> {
        let state = lock(&self.inner.state);
        let mut list: Vec<Manifest> = state
            .registry
            .values()
            .filter(|manifest| !state.disabled.contains(&manifest.id))
            .filter(|manifest| manifest.capabilities.contains(&capability))
            .filter(|manifest| {
                content_types.is_empty()
                    || content_types
                        .iter()
                        .any(|wanted| manifest.content_types.contains(wanted))
            })
            .cloned()
            .collect();
        list.sort_by_key(|manifest| (manifest.name.to_lowercase(), manifest.id.clone()));
        list
    }

    /// Whether an installed extension is enabled.
    pub fn is_enabled(&self, id: &str) -> bool {
        let state = lock(&self.inner.state);
        state.registry.contains_key(id) && !state.disabled.contains(id)
    }

    /// Enable or disable an installed extension. Disabling immediately drops
    /// its runtime; future capability calls are rejected until re-enabled.
    pub fn set_enabled(&self, id: &str, enabled: bool) -> Result<()> {
        let mut state = lock(&self.inner.state);
        if !state.registry.contains_key(id) {
            return Err(Error::NotFound(id.to_owned()));
        }

        if enabled {
            state.disabled.remove(id);
        } else {
            state.disabled.insert(id.to_owned());
            state.live.remove(id);
        }

        Ok(())
    }

    pub fn get(&self, id: &str) -> Option<Manifest> {
        lock(&self.inner.state).registry.get(id).cloned()
    }

    /// Folders that were skipped by the last scan, with the reason.
    pub fn broken(&self) -> Vec<BrokenExtension> {
        lock(&self.inner.state).broken.clone()
    }

    /// Re-read the folders, for extensions copied in by hand (development).
    /// This drops every running runtime, so edited scripts are picked up.
    pub async fn rescan(&self) -> Result<()> {
        let root = self.inner.config.root.clone();
        let (registry, broken) = blocking(move || scan(&root)).await?;

        let mut state = lock(&self.inner.state);
        let installed_ids: BTreeSet<String> = registry.keys().cloned().collect();
        state.registry = registry;
        state.disabled.retain(|id| installed_ids.contains(id));
        state.broken = broken;
        state.live.clear();

        Ok(())
    }

    // -- install / uninstall -------------------------------------------------

    /// Install (or update) `id` from the online catalog.
    ///
    /// The entry is looked up in the catalog by id (callers cannot supply a
    /// URL or checksum), the package is downloaded within the size limit and
    /// checked against the catalog's SHA-256, and its manifest must agree with
    /// the entry before the normal [`install`](Self::install) runs.
    pub async fn install_from_catalog(
        &self,
        client: &CatalogClient,
        id: &str,
    ) -> Result<InstallOutcome> {
        let catalog = client.fetch().await?;
        let entry = catalog
            .find(id)
            .ok_or_else(|| Error::Catalog(format!("'{id}' is not in the catalog")))?;

        if !entry.is_compatible() {
            return Err(Error::Incompatible {
                id: entry.id.clone(),
                api_version: entry.api_version,
            });
        }

        let bytes = client.download(entry).await?;

        // A correct checksum proves the file is the one the catalog lists; this
        // proves the catalog entry describes what is inside it.
        let manifest = Package::open(bytes.clone())?.manifest()?;

        if manifest.id != entry.id || manifest.version != entry.version {
            return Err(Error::Catalog(format!(
                "package contains '{}' {} but the catalog lists '{}' {}",
                manifest.id, manifest.version, entry.id, entry.version
            )));
        }

        self.install(bytes).await
    }

    /// Install (or update) an extension from the bytes of a zip file.
    pub async fn install(&self, package: Vec<u8>) -> Result<InstallOutcome> {
        let root = self.inner.config.root.clone();
        let staged = blocking(move || stage(&root, package)).await?;

        // Prove the script loads and exports everything it declares before
        // it can replace anything. The runtime is dropped right away.
        drop(Extension::start(staged.source.clone()).await?);

        let manifest = staged.source.manifest.clone();
        let id = manifest.id.clone();

        let lock_for_id = self.lock_for(&id);
        let _guard = lock_for_id.lock().await;

        lock(&self.inner.state).live.remove(&id);

        let root = self.inner.config.root.clone();
        let target = id.clone();
        blocking(move || commit(&root, &target, staged)).await?;

        let mut state = lock(&self.inner.state);
        let previous = state.registry.insert(id.clone(), manifest.clone());
        state.broken.retain(|broken| broken.folder != id);

        Ok(InstallOutcome {
            manifest,
            previous_version: previous.map(|previous| previous.version),
        })
    }

    pub async fn uninstall(&self, id: &str) -> Result<()> {
        if self.get(id).is_none() {
            return Err(Error::NotFound(id.to_owned()));
        }

        let lock_for_id = self.lock_for(id);
        let _guard = lock_for_id.lock().await;

        lock(&self.inner.state).live.remove(id);

        let root = self.inner.config.root.clone();
        let target = id.to_owned();

        blocking(move || {
            let trash = root.join(STAGING).join(unique("removed"));

            fs::create_dir_all(root.join(STAGING))?;
            fs::rename(root.join(&target), &trash)?;

            // Failing to delete is harmless: the folder is out of the way
            // and `.staging` is wiped on the next start.
            let _ = fs::remove_dir_all(trash);

            Ok(())
        })
        .await?;

        {
            let mut state = lock(&self.inner.state);
            state.registry.remove(id);
            state.disabled.remove(id);
        }
        lock(&self.inner.locks).remove(id);

        Ok(())
    }

    // -- runtimes ----------------------------------------------------------

    /// Number of running runtimes.
    pub fn live_count(&self) -> usize {
        lock(&self.inner.state).live.len()
    }

    /// Drop one running runtime (it restarts on the next call).
    pub fn unload(&self, id: &str) {
        lock(&self.inner.state).live.remove(id);
    }

    pub fn unload_all(&self) {
        lock(&self.inner.state).live.clear();
    }

    /// Drop runtimes unused for longer than the idle timeout. Called on every
    /// call; the app can also call it from a timer or when it goes to the
    /// background. Returns how many were dropped.
    pub fn evict_idle(&self) -> usize {
        let timeout = self.inner.config.idle_timeout;
        let mut state = lock(&self.inner.state);
        let before = state.live.len();

        state
            .live
            .retain(|_, live| live.last_used.elapsed() <= timeout);

        before - state.live.len()
    }

    fn lock_for(&self, id: &str) -> Arc<tokio::sync::Mutex<()>> {
        lock(&self.inner.locks)
            .entry(id.to_owned())
            .or_default()
            .clone()
    }

    fn touch_live(&self, id: &str) -> Option<Arc<Extension>> {
        let mut state = lock(&self.inner.state);

        match state.live.get_mut(id) {
            Some(live) if live.extension.is_alive() => {
                live.last_used = Instant::now();
                Some(live.extension.clone())
            }
            Some(_) => {
                state.live.remove(id);
                None
            }
            None => None,
        }
    }

    fn insert_live(&self, id: &str, extension: Arc<Extension>) -> bool {
        let mut state = lock(&self.inner.state);
        // Synchronize the final enabled check with set_enabled(). If disable
        // wins the state lock, this runtime is dropped instead of being cached.
        if state.disabled.contains(id) {
            return false;
        }

        state.live.insert(
            id.to_owned(),
            Live {
                extension,
                last_used: Instant::now(),
            },
        );

        while state.live.len() > self.inner.config.max_live.max(1) {
            let oldest = state
                .live
                .iter()
                .filter(|(key, _)| key.as_str() != id)
                .min_by_key(|(_, live)| live.last_used)
                .map(|(key, _)| key.clone());

            match oldest {
                Some(key) => state.live.remove(&key),
                None => break,
            };
        }
        true
    }

    async fn acquire(&self, id: &str, capability: Capability) -> Result<Arc<Extension>> {
        self.evict_idle();

        let manifest = self.get(id).ok_or_else(|| Error::NotFound(id.to_owned()))?;
        if !self.is_enabled(id) {
            return Err(Error::Disabled(id.to_owned()));
        }

        // Refuse before starting a runtime for nothing.
        if !manifest.capabilities.contains(&capability) {
            return Err(Error::Unsupported {
                id: id.to_owned(),
                capability,
            });
        }

        if let Some(extension) = self.touch_live(id) {
            return Ok(extension);
        }

        let lock_for_id = self.lock_for(id);
        let _guard = lock_for_id.lock().await;

        // Someone else may have started it while we waited.
        if let Some(extension) = self.touch_live(id) {
            return Ok(extension);
        }

        let dir = self.inner.config.root.join(id);
        let source = blocking(move || Source::from_dir(&dir)).await?;
        let extension = Arc::new(Extension::start(source).await?);

        if !self.insert_live(id, extension.clone()) {
            return Err(Error::Disabled(id.to_owned()));
        }

        Ok(extension)
    }

    /// Drop a runtime that failed in a way that leaves it unusable.
    fn discard_if_broken<T>(&self, id: &str, extension: &Arc<Extension>, result: &Result<T>) {
        if matches!(result, Err(Error::Timeout | Error::WorkerStopped)) {
            let mut state = lock(&self.inner.state);

            if state
                .live
                .get(id)
                .is_some_and(|live| Arc::ptr_eq(&live.extension, extension))
            {
                state.live.remove(id);
            }
        }
    }

    // -- calls -------------------------------------------------------------

    /// Call a capability and return the raw JSON.
    pub async fn call_json(
        &self,
        id: &str,
        capability: Capability,
        args: serde_json::Value,
    ) -> Result<serde_json::Value> {
        let extension = self.acquire(id, capability).await?;
        let result = extension
            .call_json(capability, args, self.inner.config.call_timeout)
            .await;

        self.discard_if_broken(id, &extension, &result);
        result
    }

    /// Call a capability and validate the result as `T`.
    pub async fn call<T: DeserializeOwned>(
        &self,
        id: &str,
        capability: Capability,
        args: serde_json::Value,
    ) -> Result<T> {
        let extension = self.acquire(id, capability).await?;
        let result = extension
            .call::<T>(capability, args, self.inner.config.call_timeout)
            .await;

        self.discard_if_broken(id, &extension, &result);
        result
    }

    /// Titles that are currently airing / recently updated. Pages start at 1.
    pub async fn ongoing(&self, id: &str, page: u32) -> Result<Page<ContentSummary>> {
        self.call(id, Capability::Ongoing, json!({ "page": page }))
            .await
    }

    pub async fn complete(&self, id: &str, page: u32) -> Result<Page<ContentSummary>> {
        self.call(id, Capability::Complete, json!({ "page": page }))
            .await
    }

    pub async fn trending(&self, id: &str, page: u32) -> Result<Page<ContentSummary>> {
        self.call(id, Capability::Trending, json!({ "page": page }))
            .await
    }

    pub async fn upcoming(&self, id: &str, page: u32) -> Result<Page<ContentSummary>> {
        self.call(id, Capability::Upcoming, json!({ "page": page }))
            .await
    }

    pub async fn search(&self, id: &str, query: &str, page: u32) -> Result<Page<ContentSummary>> {
        self.call(
            id,
            Capability::Search,
            json!({ "query": query, "page": page }),
        )
        .await
    }

    /// Genres/categories available from a source. This is optional and is
    /// rejected before starting the runtime when the source does not declare it.
    pub async fn genres(
        &self,
        id: &str,
        content_type: ContentType,
    ) -> Result<Vec<crate::extension::models::Genre>> {
        let manifest = self.get(id).ok_or_else(|| Error::NotFound(id.to_owned()))?;
        if !manifest.content_types.contains(&content_type) {
            return Err(Error::Unsupported {
                id: id.to_owned(),
                capability: Capability::Genres,
            });
        }

        self.call(
            id,
            Capability::Genres,
            json!({ "content_kind": content_type }),
        )
        .await
    }

    /// Titles belonging to one source-defined genre. The genre id is opaque;
    /// only the source that returned it should interpret it.
    pub async fn genre_search(
        &self,
        id: &str,
        genre_id: &str,
        content_type: ContentType,
        page: u32,
    ) -> Result<Page<ContentSummary>> {
        let manifest = self.get(id).ok_or_else(|| Error::NotFound(id.to_owned()))?;
        if !manifest.content_types.contains(&content_type) {
            return Err(Error::Unsupported {
                id: id.to_owned(),
                capability: Capability::GenreSearch,
            });
        }

        self.call(
            id,
            Capability::GenreSearch,
            json!({
                "genre_id": genre_id,
                "content_kind": content_type,
                "page": page,
            }),
        )
        .await
    }

    pub async fn details(&self, id: &str, content_id: &str) -> Result<ContentDetails> {
        self.call(id, Capability::Details, json!({ "id": content_id }))
            .await
    }

    /// Streams (anime) or page images (manga) of one episode or chapter.
    pub async fn media(
        &self,
        id: &str,
        content_id: &str,
        episode_id: &str,
    ) -> Result<Vec<MediaSource>> {
        self.call(
            id,
            Capability::Media,
            json!({ "content_id": content_id, "episode_id": episode_id }),
        )
        .await
    }
}

impl ExtensionManager {
    /// Enabled extensions whose `resolve_hosts` claim `host`, most specific
    /// claim first (ties broken by id, so the order is stable).
    ///
    /// Reads manifests only: no extension is started to answer this.
    pub fn resolver_candidates(&self, host: &str) -> Vec<String> {
        let state = lock(&self.inner.state);
        let mut found: Vec<(usize, String)> = state
            .registry
            .values()
            .filter(|manifest| !state.disabled.contains(&manifest.id))
            .filter(|manifest| manifest.capabilities.contains(&Capability::Resolve))
            .filter_map(|manifest| {
                manifest
                    .claims_host(host)
                    .map(|specificity| (specificity, manifest.id.clone()))
            })
            .collect();

        found.sort_by(|a, b| b.0.cmp(&a.0).then_with(|| a.1.cmp(&b.1)));
        found.into_iter().map(|(_, id)| id).collect()
    }

    /// Ask a resolver package to turn an embed page into a stream.
    ///
    /// `source` carries the page URL, its label and the few request headers
    /// the caller decided to share. `Ok(None)` means the package declined: the
    /// page is not one it understands.
    pub async fn resolve(&self, id: &str, source: &MediaSource) -> Result<Option<MediaSource>> {
        self.call(
            id,
            Capability::Resolve,
            json!({
                "url": source.url,
                "label": source.label,
                "headers": source.headers,
            }),
        )
        .await
    }
}

impl ExtensionManager {
    /// Search every installed source that can search (optionally only anime
    /// or only manga) and report each answer as soon as it arrives, in
    /// completion order.
    ///
    /// At most `options.concurrency` sources are queried at once, and a slow
    /// or broken source only produces its own `Err` entry. Return `false`
    /// from `on_result` to stop early (the user left the screen, say); the
    /// requests still waiting are cancelled.
    pub async fn search_all(
        &self,
        query: &str,
        page: u32,
        content_types: &[ContentType],
        options: SearchAllOptions,
        mut on_result: impl FnMut(SourceSearch) -> bool,
    ) {
        let slots = Arc::new(Semaphore::new(options.concurrency.max(1)));
        let mut tasks = JoinSet::new();

        for extension in self.list_supporting(Capability::Search, content_types) {
            let manager = self.clone();
            let slots = slots.clone();
            let query = query.to_owned();

            tasks.spawn(async move {
                // The semaphore is never closed, so this only fails if the
                // task is being torn down.
                let _slot = slots.acquire_owned().await;

                let result = tokio::time::timeout(
                    options.timeout,
                    manager.search(&extension.id, &query, page),
                )
                .await
                .unwrap_or(Err(Error::Timeout));

                SourceSearch { extension, result }
            });
        }

        while let Some(joined) = tasks.join_next().await {
            // A task only fails by panicking; there is nothing to report.
            if let Ok(answer) = joined
                && !on_result(answer)
            {
                break;
            }
        }

        // Dropping the set also cancels whatever is still running.
        tasks.abort_all();
    }
}

// ---------------------------------------------------------------------------
// Disk operations (blocking)
// ---------------------------------------------------------------------------

fn scan(root: &Path) -> Result<(BTreeMap<String, Manifest>, Vec<BrokenExtension>)> {
    let mut registry = BTreeMap::new();
    let mut broken = Vec::new();

    for entry in fs::read_dir(root)? {
        let entry = entry?;
        let folder = entry.file_name().to_string_lossy().into_owned();

        // Hidden folders (like `.staging`) are ours; symlinks and loose
        // files are not extensions.
        if folder.starts_with('.') || !entry.file_type()?.is_dir() {
            continue;
        }

        match read_manifest(&entry.path(), &folder) {
            Ok(manifest) => {
                registry.insert(folder, manifest);
            }
            Err(error) => broken.push(BrokenExtension {
                folder,
                error: error.to_string(),
            }),
        }
    }

    broken.sort_by(|a, b| a.folder.cmp(&b.folder));

    Ok((registry, broken))
}

/// Cheap validation used by the scan: the manifest parses, matches the folder
/// name, and its entry file exists. The script itself is not loaded.
fn read_manifest(dir: &Path, folder: &str) -> Result<Manifest> {
    let path = dir.join("manifest.json");

    let length = fs::metadata(&path)
        .map_err(|e| Error::Manifest(format!("cannot read manifest.json: {e}")))?
        .len();

    if length > MAX_MANIFEST_BYTES {
        return Err(Error::Manifest("manifest.json is too large".into()));
    }

    let manifest = Manifest::parse(&fs::read_to_string(&path)?)?;

    if manifest.id != folder {
        return Err(Error::Manifest(format!(
            "the folder name must match the extension id '{}'",
            manifest.id
        )));
    }

    if !fs::symlink_metadata(dir.join(&manifest.entry)).is_ok_and(|m| m.is_file()) {
        return Err(Error::Package(format!(
            "the entry script '{}' is missing",
            manifest.entry
        )));
    }

    Ok(manifest)
}

/// A scratch folder that deletes itself unless it was moved into place.
struct StagingDir {
    path: PathBuf,
    armed: bool,
}

impl Drop for StagingDir {
    fn drop(&mut self) {
        if self.armed {
            let _ = fs::remove_dir_all(&self.path);
        }
    }
}

struct Staged {
    dir: StagingDir,
    source: Source,
}

fn stage(root: &Path, package: Vec<u8>) -> Result<Staged> {
    let mut package = Package::open(package)?;

    // Fail on a bad manifest before touching the disk.
    package.manifest()?;

    let staging = root.join(STAGING);
    fs::create_dir_all(&staging)?;

    let dir = StagingDir {
        path: staging.join(unique("new")),
        armed: true,
    };

    package.extract_to(&dir.path)?;

    let source = Source::from_dir(&dir.path)?;

    Ok(Staged { dir, source })
}

/// Swap the staged folder in for `<root>/<id>`, restoring the old one if the
/// swap fails half way.
fn commit(root: &Path, id: &str, mut staged: Staged) -> Result<()> {
    let destination = root.join(id);

    let backup = if fs::symlink_metadata(&destination).is_ok() {
        let backup = root.join(STAGING).join(unique("old"));

        fs::rename(&destination, &backup)?;
        Some(backup)
    } else {
        None
    };

    if let Err(error) = fs::rename(&staged.dir.path, &destination) {
        if let Some(backup) = &backup {
            let _ = fs::rename(backup, &destination);
        }

        return Err(error.into());
    }

    staged.dir.armed = false;

    if let Some(backup) = backup {
        let _ = fs::remove_dir_all(backup);
    }

    Ok(())
}

#[cfg(test)]
mod enabled_tests {
    use super::*;

    fn manager_with_extension() -> (ExtensionManager, PathBuf) {
        let root = std::env::temp_dir().join(unique("kyounime-enabled-test"));
        fs::create_dir_all(root.join("site")).unwrap();
        fs::write(
            root.join("site").join("manifest.json"),
            r#"{"id":"site","name":"Site","version":"1.0.0","api_version":1,"content_types":["anime"],"capabilities":["search"]}"#,
        )
        .unwrap();
        fs::write(root.join("site").join("index.js"), "export default {};").unwrap();
        let manager = ExtensionManager::open(ManagerConfig::new(&root)).unwrap();
        (manager, root)
    }

    #[test]
    fn disabled_extensions_are_hidden_from_capability_lists_but_remain_installed() {
        let (manager, root) = manager_with_extension();
        assert!(manager.is_enabled("site"));
        assert_eq!(manager.list_supporting(Capability::Search, &[]).len(), 1);
        manager.set_enabled("site", false).unwrap();
        assert!(!manager.is_enabled("site"));
        assert!(manager.list_supporting(Capability::Search, &[]).is_empty());
        assert!(manager.get("site").is_some());
        manager.set_enabled("site", true).unwrap();
        assert!(manager.is_enabled("site"));
        assert_eq!(manager.list_supporting(Capability::Search, &[]).len(), 1);
        let _ = fs::remove_dir_all(root);
    }

    #[test]
    fn cannot_change_enabled_state_for_an_unknown_extension() {
        let (manager, root) = manager_with_extension();
        assert!(
            matches!(manager.set_enabled("missing", false), Err(Error::NotFound(id)) if id == "missing")
        );
        let _ = fs::remove_dir_all(root);
    }

    #[tokio::test]
    async fn disabled_extensions_cannot_execute_capabilities() {
        let (manager, root) = manager_with_extension();
        manager.set_enabled("site", false).unwrap();
        let result = manager.search("site", "query", 1).await;
        assert!(matches!(result, Err(Error::Disabled(id)) if id == "site"));
        let _ = fs::remove_dir_all(root);
    }
}
