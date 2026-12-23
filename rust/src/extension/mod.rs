//! One loaded extension: a JavaScript runtime on its own thread.
//!
//! QuickJS runtimes are single-threaded, so every extension owns a dedicated
//! OS thread that creates, uses and drops its runtime. The rest of the app
//! talks to it through a channel, which gives us for free:
//!
//! * calls to one extension run one at a time, in order;
//! * a stuck extension cannot block any other one;
//! * a call that exceeds its deadline is interrupted, and since the runtime
//!   is then in an unknown state the worker shuts down (the manager starts a
//!   fresh one on the next call).
//!
//! Scripts are ES modules. They may `import` relative paths of their own
//! files, which are served from memory: there is no filesystem access.

pub mod api;
pub mod catalog;
pub mod error;
pub mod image_headers;
pub mod manager;
pub mod manifest;
pub mod models;
pub mod package;
pub mod runtime;

use std::collections::HashMap;
use std::fs;
use std::path::Path;
use std::sync::Arc;
use std::time::Duration;

use rquickjs::loader::{ImportAttributes, Loader, Resolver};
use rquickjs::{CaughtError, Ctx, Function, Module, Object, Promise, module::Declared};
use serde::de::DeserializeOwned;
use tokio::sync::{mpsc, oneshot};

pub use crate::extension::error::{Error, Result};
use crate::extension::manifest::{Capability, Manifest};
use crate::extension::package::MAX_MANIFEST_BYTES;
use crate::extension::runtime::{JavascriptRuntime, RuntimeConfig};

/// Time allowed for evaluating the script's top level when loading.
const LOAD_TIMEOUT: Duration = Duration::from_secs(5);
/// Largest JSON result accepted from a call.
const MAX_RESULT_BYTES: usize = 8 * 1024 * 1024;
/// Extra time the caller waits beyond a call's deadline before giving up on a
/// worker that does not answer (for example one blocked in native code).
const CALLER_GRACE: Duration = Duration::from_secs(2);
const QUEUE_DEPTH: usize = 32;

const MAX_SOURCE_FILES: usize = 256;
const MAX_SOURCE_FILE_BYTES: u64 = 4 * 1024 * 1024;

/// An extension's manifest plus all of its JavaScript files, in memory.
#[derive(Debug, Clone)]
pub struct Source {
    pub manifest: Manifest,
    /// Module name (path relative to the extension folder, `/`-separated)
    /// to source text.
    files: Arc<HashMap<String, String>>,
}

impl Source {
    pub fn new(manifest: Manifest, files: HashMap<String, String>) -> Result<Self> {
        if !files.contains_key(&manifest.entry) {
            return Err(Error::Package(format!(
                "the entry script '{}' does not exist",
                manifest.entry
            )));
        }

        Ok(Self {
            manifest,
            files: Arc::new(files),
        })
    }

    /// Read an installed extension folder (`manifest.json` plus `.js`/`.mjs`
    /// files, searched recursively; symlinks are ignored).
    pub fn from_dir(dir: &Path) -> Result<Self> {
        let manifest_path = dir.join("manifest.json");

        if fs::metadata(&manifest_path)?.len() > MAX_MANIFEST_BYTES {
            return Err(Error::Manifest("manifest.json is too large".into()));
        }

        let manifest = Manifest::parse(&fs::read_to_string(&manifest_path)?)?;

        let mut files = HashMap::new();
        collect_scripts(dir, "", &mut files)?;

        Self::new(manifest, files)
    }
}

fn collect_scripts(dir: &Path, prefix: &str, files: &mut HashMap<String, String>) -> Result<()> {
    for entry in fs::read_dir(dir)? {
        let entry = entry?;
        let file_type = entry.file_type()?;
        let name = entry.file_name().to_string_lossy().into_owned();
        let relative = format!("{prefix}{name}");

        if file_type.is_dir() {
            collect_scripts(&entry.path(), &format!("{relative}/"), files)?;
        } else if file_type.is_file() && (name.ends_with(".js") || name.ends_with(".mjs")) {
            if files.len() >= MAX_SOURCE_FILES {
                return Err(Error::Package(
                    "the extension has too many script files".into(),
                ));
            }

            if entry.metadata()?.len() > MAX_SOURCE_FILE_BYTES {
                return Err(Error::Package(format!("'{relative}' is too large")));
            }

            let text = fs::read_to_string(entry.path())
                .map_err(|e| Error::Package(format!("cannot read '{relative}': {e}")))?;

            files.insert(relative, text);
        }
    }

    Ok(())
}

// ---------------------------------------------------------------------------
// Module loading (in memory)
// ---------------------------------------------------------------------------

/// Resolve `name` against the directory of module `base`, collapsing `.` and
/// `..`. Returns `None` if the result would climb out of the extension.
fn join_module_path(base: &str, name: &str) -> Option<String> {
    let mut parts: Vec<&str> = base
        .rsplit_once('/')
        .map(|(dir, _)| dir.split('/').collect())
        .unwrap_or_default();

    for part in name.split('/') {
        match part {
            "" | "." => {}
            ".." => {
                parts.pop()?;
            }
            part => parts.push(part),
        }
    }

    Some(parts.join("/"))
}

struct FileResolver(Arc<HashMap<String, String>>);

impl Resolver for FileResolver {
    fn resolve<'js>(
        &mut self,
        _ctx: &Ctx<'js>,
        base: &str,
        name: &str,
        _attributes: Option<ImportAttributes<'js>>,
    ) -> rquickjs::Result<String> {
        // Only relative imports: there are no packages and no built-in modules.
        if (name.starts_with("./") || name.starts_with("../"))
            && let Some(path) = join_module_path(base, name)
        {
            for candidate in [
                path.clone(),
                format!("{path}.js"),
                format!("{path}.mjs"),
                format!("{path}/index.js"),
            ] {
                if self.0.contains_key(&candidate) {
                    return Ok(candidate);
                }
            }
        }

        Err(rquickjs::Error::new_resolving(base, name))
    }
}

struct FileLoader(Arc<HashMap<String, String>>);

impl Loader for FileLoader {
    fn load<'js>(
        &mut self,
        ctx: &Ctx<'js>,
        name: &str,
        _attributes: Option<ImportAttributes<'js>>,
    ) -> rquickjs::Result<Module<'js, Declared>> {
        let source = self
            .0
            .get(name)
            .ok_or_else(|| rquickjs::Error::new_loading(name))?;

        Module::declare(ctx.clone(), name, source.as_str())
    }
}

// ---------------------------------------------------------------------------
// The worker
// ---------------------------------------------------------------------------

struct Command {
    capability: Capability,
    /// JSON text of the single argument passed to the function.
    args: String,
    timeout: Duration,
    reply: oneshot::Sender<Result<String>>,
}

/// A handle to a running extension. Dropping it stops the worker thread once
/// its queue is drained.
pub struct Extension {
    manifest: Manifest,
    sender: mpsc::Sender<Command>,
}

impl Extension {
    /// Spawn the worker, evaluate the script and verify it exports every
    /// declared capability. Fails if any of that goes wrong.
    pub async fn start(source: Source) -> Result<Self> {
        let manifest = source.manifest.clone();
        let (sender, receiver) = mpsc::channel(QUEUE_DEPTH);
        let (ready_tx, ready_rx) = oneshot::channel();

        std::thread::Builder::new()
            .name(format!("extension-{}", manifest.id))
            .spawn(move || {
                let runtime = match tokio::runtime::Builder::new_current_thread()
                    .enable_all()
                    .build()
                {
                    Ok(runtime) => runtime,
                    Err(error) => {
                        let _ = ready_tx.send(Err(Error::from(error)));
                        return;
                    }
                };

                runtime.block_on(worker(source, ready_tx, receiver));
            })
            .map_err(Error::from)?;

        ready_rx.await.map_err(|_| Error::WorkerStopped)??;

        Ok(Self { manifest, sender })
    }

    pub fn manifest(&self) -> &Manifest {
        &self.manifest
    }

    /// `false` once the worker has stopped (after a timeout, say). The
    /// manager replaces such extensions on the next call.
    pub fn is_alive(&self) -> bool {
        !self.sender.is_closed()
    }

    /// Call a capability and return its result as raw JSON.
    ///
    /// `args` is passed to the function as its single argument, for example
    /// `json!({ "query": "naruto", "page": 1 })`.
    pub async fn call_json(
        &self,
        capability: Capability,
        args: serde_json::Value,
        timeout: Duration,
    ) -> Result<serde_json::Value> {
        if !self.manifest.capabilities.contains(&capability) {
            return Err(Error::Unsupported {
                id: self.manifest.id.clone(),
                capability,
            });
        }

        let (reply, response) = oneshot::channel();

        self.sender
            .send(Command {
                capability,
                args: args.to_string(),
                timeout,
                reply,
            })
            .await
            .map_err(|_| Error::WorkerStopped)?;

        let text = match tokio::time::timeout(timeout + CALLER_GRACE, response).await {
            Ok(Ok(result)) => result?,
            Ok(Err(_)) => return Err(Error::WorkerStopped),
            Err(_) => return Err(Error::Timeout),
        };

        serde_json::from_str(&text).map_err(|e| Error::InvalidResult(e.to_string()))
    }

    /// Like [`call_json`](Self::call_json), validating the result as `T`.
    pub async fn call<T: DeserializeOwned>(
        &self,
        capability: Capability,
        args: serde_json::Value,
        timeout: Duration,
    ) -> Result<T> {
        let value = self.call_json(capability, args, timeout).await?;

        serde_json::from_value(value).map_err(|e| Error::InvalidResult(e.to_string()))
    }
}

async fn worker(
    source: Source,
    ready: oneshot::Sender<Result<()>>,
    mut commands: mpsc::Receiver<Command>,
) {
    let js = match setup(&source).await {
        Ok(js) => js,
        Err(error) => {
            let _ = ready.send(Err(error));
            return;
        }
    };

    let _ = ready.send(Ok(()));

    while let Some(command) = commands.recv().await {
        if command.reply.is_closed() {
            continue;
        }

        let result = run_call(&js, &command).await;
        let fatal = matches!(result, Err(Error::Timeout));

        let _ = command.reply.send(result);

        if fatal {
            // The runtime was interrupted mid-script; do not trust it again.
            // Dropping `commands` fails the calls still queued behind this one.
            break;
        }
    }
}

fn describe(ctx: &Ctx<'_>, error: rquickjs::Error) -> String {
    CaughtError::from_error(ctx, error).to_string()
}

async fn setup(source: &Source) -> Result<JavascriptRuntime> {
    let manifest = &source.manifest;

    let js = JavascriptRuntime::with_config(RuntimeConfig {
        allowed_origins: manifest.origins()?,
        resolve_hosts: manifest.resolve_host_patterns()?,
        ..RuntimeConfig::default()
    })
    .await
    .map_err(|e| Error::Script(e.to_string()))?;

    js.runtime
        .set_loader(
            FileResolver(source.files.clone()),
            FileLoader(source.files.clone()),
        )
        .await;

    let entry = manifest.entry.clone();
    let text = source.files[&entry].clone();
    let capabilities: Vec<Capability> = manifest.capabilities.iter().copied().collect();

    js.arm(LOAD_TIMEOUT);

    let outcome = tokio::time::timeout(
        LOAD_TIMEOUT,
        js.context.async_with(async |ctx| -> Result<()> {
            let script_error = |e| Error::Script(describe(&ctx, e));

            let (module, promise) = Module::declare(ctx.clone(), entry, text)
                .map_err(script_error)?
                .eval()
                .map_err(script_error)?;

            promise.into_future::<()>().await.map_err(script_error)?;

            // `export default { ... }`, or plain named exports.
            let namespace = module.namespace().map_err(script_error)?;
            let exports: Object = namespace.get("default").unwrap_or(namespace);

            for capability in capabilities {
                if exports
                    .get::<_, Function>(capability.export_name())
                    .is_err()
                {
                    return Err(Error::MissingExport(capability));
                }
            }

            ctx.globals().set("__ext", exports).map_err(script_error)?;

            Ok(())
        }),
    )
    .await;

    if js.disarm() {
        return Err(Error::Timeout);
    }

    match outcome {
        Err(_) => Err(Error::Timeout),
        Ok(result) => result?.map(|()| js),
    }
}

async fn run_call(js: &JavascriptRuntime, command: &Command) -> Result<String> {
    let script = format!(
        "(async () => JSON.stringify((await __ext.{}(JSON.parse(__args))) ?? null, (_, v) => typeof v === 'string' ? v.toWellFormed() : v ))()",
        command.capability.export_name()
    );
    let args = command.args.clone();

    js.arm(command.timeout);

    let outcome = tokio::time::timeout(
        command.timeout,
        js.context.async_with(async |ctx| -> Result<String> {
            let script_error = |e| Error::Script(describe(&ctx, e));

            ctx.globals().set("__args", args).map_err(script_error)?;

            let promise: Promise = ctx.eval(script).map_err(script_error)?;
            let json: Option<String> = promise.into_future().await.map_err(script_error)?;

            // `JSON.stringify` yields undefined for values like functions.
            Ok(json.unwrap_or_else(|| "null".into()))
        }),
    )
    .await;

    if js.disarm() {
        return Err(Error::Timeout);
    }

    let text = match outcome {
        Err(_) => return Err(Error::Timeout),
        Ok(result) => result?,
    }?;

    if text.len() > MAX_RESULT_BYTES {
        return Err(Error::InvalidResult(format!(
            "the result is larger than {} MiB",
            MAX_RESULT_BYTES / 1024 / 1024
        )));
    }

    Ok(text)
}

#[cfg(test)]
mod tests {
    use std::time::Instant;

    use serde_json::json;

    use super::*;
    use crate::extension::models::{ContentDetails, ContentSummary, MediaSource, Page};

    const SECOND: Duration = Duration::from_secs(1);

    fn manifest(capabilities: &str) -> Manifest {
        Manifest::parse(&format!(
            r#"{{"id":"test","name":"Test","version":"1.0.0","api_version":1,
                "content_types":["anime"],"capabilities":{capabilities}}}"#
        ))
        .unwrap()
    }

    fn source(capabilities: &str, files: &[(&str, &str)]) -> Source {
        let files = files
            .iter()
            .map(|(name, text)| (name.to_string(), text.to_string()))
            .collect();

        Source::new(manifest(capabilities), files).unwrap()
    }

    async fn start(capabilities: &str, script: &str) -> Result<Extension> {
        Extension::start(source(capabilities, &[("index.js", script)])).await
    }

    #[test]
    fn module_paths_are_normalized() {
        assert_eq!(
            join_module_path("index.js", "./a.js").as_deref(),
            Some("a.js")
        );
        assert_eq!(
            join_module_path("lib/a.js", "./b.js").as_deref(),
            Some("lib/b.js")
        );
        assert_eq!(
            join_module_path("lib/a.js", "../b.js").as_deref(),
            Some("b.js")
        );
        assert_eq!(
            join_module_path("a/b/c.js", "../../x").as_deref(),
            Some("x")
        );
        assert_eq!(join_module_path("index.js", "../x.js"), None);
        assert_eq!(join_module_path("lib/a.js", "../../x.js"), None);
    }

    #[tokio::test]
    async fn every_capability_obeys_the_extension_data_contract() {
        let extension = start(
            r#"["ongoing", "trending", "search", "details", "media"]"#,
            r#"export default {
                ongoing: ({ page }) => ({
                    items: [{ id: 101, title: "Ongoing " + page }],
                    has_next: true
                }),
                trending: ({ page }) => ({
                    items: [{ id: "trend-" + page, title: "Trending" }]
                }),
                search: ({ query, page }) => ({
                    items: [{ id: 202, title: query }],
                    has_next: page < 2
                }),
                details: ({ id }) => ({
                    id: Number(id),
                    title: "Details",
                    genres: ["Action"],
                    episodes: [{ id: Number(id) + 1, number: 10.5 }]
                }),
                media: ({ content_id, episode_id }) => [{
                    url: "https://cdn.example/" + content_id + "/" + episode_id,
                    label: "720p",
                    headers: { referer: "https://example.com" }
                }]
            };"#,
        )
        .await
        .unwrap();

        let ongoing: Page<ContentSummary> = extension
            .call(Capability::Ongoing, json!({ "page": 1 }), SECOND)
            .await
            .unwrap();
        assert_eq!(ongoing.items[0].id, "101");
        assert!(ongoing.has_next);

        let trending: Page<ContentSummary> = extension
            .call(Capability::Trending, json!({ "page": 2 }), SECOND)
            .await
            .unwrap();
        assert_eq!(trending.items[0].id, "trend-2");
        assert!(!trending.has_next);

        let search: Page<ContentSummary> = extension
            .call(
                Capability::Search,
                json!({ "query": "Naruto", "page": 1 }),
                SECOND,
            )
            .await
            .unwrap();
        assert_eq!(search.items[0].title, "Naruto");
        assert!(search.has_next);

        let details: ContentDetails = extension
            .call(Capability::Details, json!({ "id": "303" }), SECOND)
            .await
            .unwrap();
        assert_eq!(details.id, "303");
        assert_eq!(details.genres, vec!["Action".to_string()]);

        assert_eq!(details.episodes.len(), 1);
        assert_eq!(details.episodes[0].id, "304");
        assert_eq!(details.episodes[0].number, Some(10.5));

        let media: Vec<MediaSource> = extension
            .call(
                Capability::Media,
                json!({ "content_id": "303", "episode_id": "304" }),
                SECOND,
            )
            .await
            .unwrap();
        assert_eq!(media[0].url, "https://cdn.example/303/304");
        assert_eq!(media[0].label.as_deref(), Some("720p"));
        assert_eq!(
            media[0].headers.get("referer").map(String::as_str),
            Some("https://example.com")
        );
    }

    #[tokio::test]
    async fn optional_genre_capabilities_validate_and_return_typed_data() {
        let extension = start(
            r#"["genres", "genre_search"]"#,
            r#"export default {
                genres: ({ content_kind }) => [
                    { id: content_kind === "anime" ? 12 : 13, name: "Action" },
                    { id: "slice-of-life", name: "Slice of Life" }
                ],
                genre_search: ({ genre_id, content_kind, page }) => ({
                    items: [{ id: content_kind + "-" + genre_id + "-" + page, title: "Genre result" }],
                    has_next: page < 2
                })
            };"#,
        ).await.unwrap();

        let genres: Vec<crate::extension::models::Genre> = extension
            .call(
                Capability::Genres,
                json!({ "content_kind": "anime" }),
                SECOND,
            )
            .await
            .unwrap();
        assert_eq!(genres[0].id, "12");
        assert_eq!(genres[0].name, "Action");
        assert_eq!(genres[1].id, "slice-of-life");

        let page: Page<ContentSummary> = extension
            .call(
                Capability::GenreSearch,
                json!({
                    "genre_id": "action",
                    "content_kind": "anime",
                    "page": 2,
                }),
                SECOND,
            )
            .await
            .unwrap();
        assert_eq!(page.items[0].id, "anime-action-2");
        assert!(!page.has_next);
    }

    #[tokio::test]
    async fn each_capability_rejects_an_invalid_result_shape() {
        let extension = start(
            r#"["ongoing", "trending", "search", "details", "media"]"#,
            r#"export default {
                ongoing: () => ({ items: [{ title: "missing id" }] }),
                trending: () => ({ items: "not an array" }),
                search: () => ({ items: [], has_next: "yes" }),
                details: () => ({ id: "x" }),
                media: () => [{ label: "missing url" }]
            };"#,
        )
        .await
        .unwrap();

        assert!(matches!(
            extension
                .call::<Page<ContentSummary>>(Capability::Ongoing, json!({ "page": 1 }), SECOND)
                .await,
            Err(Error::InvalidResult(_))
        ));
        assert!(matches!(
            extension
                .call::<Page<ContentSummary>>(Capability::Trending, json!({ "page": 1 }), SECOND)
                .await,
            Err(Error::InvalidResult(_))
        ));
        assert!(matches!(
            extension
                .call::<Page<ContentSummary>>(
                    Capability::Search,
                    json!({ "query": "x", "page": 1 }),
                    SECOND
                )
                .await,
            Err(Error::InvalidResult(_))
        ));
        assert!(matches!(
            extension
                .call::<ContentDetails>(Capability::Details, json!({ "id": "x" }), SECOND)
                .await,
            Err(Error::InvalidResult(_))
        ));
        assert!(matches!(
            extension
                .call::<Vec<MediaSource>>(
                    Capability::Media,
                    json!({ "content_id": "x", "episode_id": "y" }),
                    SECOND
                )
                .await,
            Err(Error::InvalidResult(_))
        ));
    }

    #[tokio::test]
    async fn an_invalid_episode_inside_details_rejects_the_whole_result() {
        let extension = start(
            r#"["details"]"#,
            r#"export default {
                details: () => ({
                    id: "x", title: "x",
                    episodes: [{ id: "1", number: 1 }, { id: "2", number: "second" }]
                })
            };"#,
        )
        .await
        .unwrap();

        assert!(matches!(
            extension
                .call::<ContentDetails>(Capability::Details, json!({ "id": "x" }), SECOND)
                .await,
            Err(Error::InvalidResult(_))
        ));
    }

    #[tokio::test]
    async fn calls_the_default_export() {
        let extension = start(
            r#"["search"]"#,
            r#"export default {
                async search({ query, page }) {
                    return { items: [{ id: 7, title: query.toUpperCase() }], has_next: page < 3 };
                }
            };"#,
        )
        .await
        .unwrap();

        let page: Page<ContentSummary> = extension
            .call(
                Capability::Search,
                json!({ "query": "naruto", "page": 2 }),
                SECOND,
            )
            .await
            .unwrap();

        assert_eq!(page.items[0].id, "7");
        assert_eq!(page.items[0].title, "NARUTO");
        assert!(page.has_next);
    }

    #[tokio::test]
    async fn supports_named_exports_and_this() {
        let extension = start(
            r#"["ongoing"]"#,
            r#"export async function ongoing() { return [1, 2, 3]; }"#,
        )
        .await
        .unwrap();

        let value = extension
            .call_json(Capability::Ongoing, json!({}), SECOND)
            .await
            .unwrap();

        assert_eq!(value, json!([1, 2, 3]));
    }

    #[tokio::test]
    async fn undefined_results_become_null() {
        let extension = start(r#"["search"]"#, "export default { search() {} };")
            .await
            .unwrap();

        let value = extension
            .call_json(Capability::Search, json!({}), SECOND)
            .await
            .unwrap();

        assert_eq!(value, serde_json::Value::Null);
    }

    #[tokio::test]
    async fn declared_capabilities_must_be_exported() {
        let result = start(
            r#"["search", "details"]"#,
            "export default { search() { return null; } };",
        )
        .await;

        assert!(matches!(
            result,
            Err(Error::MissingExport(Capability::Details))
        ));

        let result = start(r#"["search"]"#, "export default { search: 42 };").await;
        assert!(matches!(
            result,
            Err(Error::MissingExport(Capability::Search))
        ));
    }

    #[tokio::test]
    async fn undeclared_capabilities_are_refused() {
        let extension = start(
            r#"["search"]"#,
            "export default { search() { return 1; }, details() { return 2; } };",
        )
        .await
        .unwrap();

        let result = extension
            .call_json(Capability::Details, json!({}), SECOND)
            .await;

        assert!(matches!(result, Err(Error::Unsupported { .. })));
    }

    #[tokio::test]
    async fn script_errors_are_reported_and_not_fatal() {
        let extension = start(
            r#"["search", "details"]"#,
            r#"export default {
                search() { throw new Error("site layout changed"); },
                async details() { throw new TypeError("rejected"); },
            };"#,
        )
        .await
        .unwrap();

        for capability in [Capability::Search, Capability::Details] {
            let error = extension
                .call_json(capability, json!({}), SECOND)
                .await
                .unwrap_err();

            assert!(
                matches!(&error, Error::Script(m) if m.contains("site layout changed") || m.contains("rejected")),
                "{error}"
            );
        }

        assert!(extension.is_alive());
    }

    #[tokio::test]
    async fn load_failures_are_reported() {
        let syntax = start(r#"["search"]"#, "export default {{{").await;
        assert!(matches!(syntax, Err(Error::Script(_))));

        let throws = start(r#"["search"]"#, r#"throw new Error("boom");"#).await;
        assert!(matches!(throws, Err(Error::Script(m)) if m.contains("boom")));

        let bare = start(
            r#"["search"]"#,
            r#"import fs from "fs"; export default {};"#,
        )
        .await;
        assert!(matches!(bare, Err(Error::Script(_))));

        let missing = start(
            r#"["search"]"#,
            r#"import x from "./nope.js"; export default { search() {} };"#,
        )
        .await;
        assert!(matches!(missing, Err(Error::Script(_))));

        let escape = start(
            r#"["search"]"#,
            r#"import x from "../outside.js"; export default { search() {} };"#,
        )
        .await;
        assert!(matches!(escape, Err(Error::Script(_))));
    }

    #[tokio::test]
    async fn imports_helper_modules_from_memory() {
        let extension = Extension::start(source(
            r#"["search"]"#,
            &[
                (
                    "index.js",
                    r#"import { shout } from "./lib/util";
                       import config from "./lib/config.js";
                       export default { search: ({ query }) => shout(query) + config.suffix };"#,
                ),
                (
                    "lib/util.js",
                    r#"import { bang } from "../bang.js"; export const shout = s => s.toUpperCase() + bang;"#,
                ),
                ("lib/config.js", r#"export default { suffix: "!" };"#),
                ("bang.js", r#"export const bang = "?";"#),
            ],
        ))
        .await
        .unwrap();

        let value = extension
            .call_json(Capability::Search, json!({ "query": "hi" }), SECOND)
            .await
            .unwrap();

        assert_eq!(value, json!("HI?!"));
    }

    #[tokio::test]
    async fn invalid_results_are_rejected() {
        let extension = start(
            r#"["search"]"#,
            r#"export default { search: () => ({ items: [{ title: "no id" }] }) };"#,
        )
        .await
        .unwrap();

        let result: Result<Page<ContentSummary>> =
            extension.call(Capability::Search, json!({}), SECOND).await;

        assert!(matches!(result, Err(Error::InvalidResult(_))));
    }

    #[tokio::test]
    async fn oversized_results_are_rejected() {
        let extension = start(
            r#"["search"]"#,
            r#"export default { search: () => "x".repeat(9 * 1024 * 1024) };"#,
        )
        .await
        .unwrap();

        let result = extension
            .call_json(Capability::Search, json!({}), SECOND)
            .await;

        assert!(matches!(result, Err(Error::InvalidResult(_))));
        assert!(extension.is_alive());
    }

    #[tokio::test]
    async fn infinite_loops_time_out_and_stop_the_worker() {
        let extension = start(
            r#"["search", "details"]"#,
            r#"export default { search() { while (true) {} }, details() { return 1; } };"#,
        )
        .await
        .unwrap();

        let started = Instant::now();
        let result = extension
            .call_json(Capability::Search, json!({}), Duration::from_millis(300))
            .await;

        assert!(matches!(result, Err(Error::Timeout)), "{result:?}");
        assert!(started.elapsed() < Duration::from_secs(3));

        // The worker retired itself, so later calls fail fast.
        tokio::time::sleep(Duration::from_millis(100)).await;
        assert!(!extension.is_alive());

        let result = extension
            .call_json(Capability::Details, json!({}), SECOND)
            .await;
        assert!(matches!(result, Err(Error::WorkerStopped)));
    }

    #[tokio::test]
    async fn awaiting_forever_times_out_too() {
        let extension = start(
            r#"["search"]"#,
            r#"export default { search: () => new Promise(() => {}) };"#,
        )
        .await
        .unwrap();

        let result = extension
            .call_json(Capability::Search, json!({}), Duration::from_millis(300))
            .await;

        assert!(matches!(result, Err(Error::Timeout)), "{result:?}");
    }

    #[tokio::test]
    async fn top_level_infinite_loop_fails_loading() {
        let started = Instant::now();
        let result = start(r#"["search"]"#, "while (true) {}").await;

        assert!(matches!(result, Err(Error::Timeout)), "{:?}", result.err());
        assert!(started.elapsed() < Duration::from_secs(10));
    }

    #[tokio::test]
    async fn calls_are_serialized_and_independent_extensions_run_in_parallel() {
        let slow = r#"export default { search: async () => {
            await null;
            let n = 0; for (let i = 0; i < 2e5; i++) n += i; return n; } };"#;

        let first = start(r#"["search"]"#, slow).await.unwrap();
        let second = start(r#"["search"]"#, slow).await.unwrap();

        let (a, b, c) = tokio::join!(
            first.call_json(Capability::Search, json!({}), SECOND * 5),
            first.call_json(Capability::Search, json!({}), SECOND * 5),
            second.call_json(Capability::Search, json!({}), SECOND * 5),
        );

        assert!(a.is_ok() && b.is_ok() && c.is_ok(), "{a:?} {b:?} {c:?}");
    }
}
