//! `kyx`: develop, test and package extensions from the terminal.
//!
//! ```text
//! cargo kyx init   my_source --content-type anime
//! cargo kyx run    my_source                # every declared capability
//! cargo kyx run    my_source -c search -q naruto --watch
//! cargo kyx check  my_source
//! cargo kyx bundle my_source                # -> my_source-0.1.0.zip
//! ```
//!
//! It runs the extension through exactly the same code as the app (same
//! runtime, limits, origin checks and result validation), so what you see
//! here is what the app will get.

use std::collections::BTreeMap;
use std::fs;
use std::io::Write as _;
use std::path::{Path, PathBuf};
use std::process::ExitCode;
use std::time::{Duration, Instant, SystemTime};

use clap::{Args, Parser, Subcommand, ValueEnum};
use rust_lib_kyounime::extension::error::Error;
use rust_lib_kyounime::extension::manifest::{Capability, ContentType, is_valid_id};
use rust_lib_kyounime::extension::models::{
    ContentDetails, ContentSummary, Episode, Genre, MediaSource, Page, StreamFormat,
};
use rust_lib_kyounime::extension::package::Package;
use rust_lib_kyounime::extension::{Extension, Source};
use rust_lib_kyounime::media::{
    MediaFormat, MediaReference, MediaResolverRegistry, MediaSourceKind, ResolvedMedia, classify,
};
use serde::Serialize;
use serde::de::DeserializeOwned;
use serde_json::{Value, json};

const ALL_CAPABILITIES: [Capability; 10] = [
    Capability::Ongoing,
    Capability::Complete,
    Capability::Trending,
    Capability::Upcoming,
    Capability::Search,
    Capability::Genres,
    Capability::GenreSearch,
    Capability::Details,
    Capability::Media,
    Capability::Resolve,
];

#[derive(Parser)]
#[command(
    name = "kyx",
    version,
    about = "Develop, test and package KyouNime extensions"
)]
struct Cli {
    #[command(subcommand)]
    command: Command,
}

#[derive(Subcommand)]
enum Command {
    /// Run capabilities and show what the app would receive
    Run(RunArgs),
    /// Validate an extension: manifest, exports and common mistakes
    Check {
        /// Extension folder or .zip
        path: PathBuf,
    },
    /// Build the .zip that users install
    Bundle(BundleArgs),
    /// Create a new extension from a template
    Init(InitArgs),
    /// Work with media sources and embed providers
    Media {
        #[command(subcommand)]
        command: MediaCommand,
    },
}

#[derive(Subcommand)]
enum MediaCommand {
    /// Resolve an embed or media URL into a playable stream
    Resolve(ResolveArgs),
}

#[derive(Args)]
struct ResolveArgs {
    /// Embed page or media URL (as returned in a MediaSource)
    url: String,
    /// Request header sent while resolving, as "Name: value" (repeatable)
    #[arg(short = 'H', long = "header", value_name = "NAME: VALUE")]
    headers: Vec<String>,
    /// Shortcut for --header "Referer: <url>"
    #[arg(long)]
    referer: Option<String>,
    /// Print the result as JSON
    #[arg(long)]
    json: bool,
}

#[derive(Clone, Copy, ValueEnum)]
enum Cap {
    Ongoing,
    Complete,
    Trending,
    Upcoming,
    Search,
    Genres,
    GenreSearch,
    Details,
    Media,
    Resolve,
}

impl From<Cap> for Capability {
    fn from(cap: Cap) -> Self {
        match cap {
            Cap::Ongoing => Capability::Ongoing,
            Cap::Complete => Capability::Complete,
            Cap::Trending => Capability::Trending,
            Cap::Upcoming => Capability::Upcoming,
            Cap::Search => Capability::Search,
            Cap::Genres => Capability::Genres,
            Cap::GenreSearch => Capability::GenreSearch,
            Cap::Details => Capability::Details,
            Cap::Media => Capability::Media,
            Cap::Resolve => Capability::Resolve,
        }
    }
}

#[derive(Clone, Copy, ValueEnum)]
enum Kind {
    Anime,
    Manga,
}

#[derive(Args)]
struct RunArgs {
    /// Extension folder or .zip
    path: PathBuf,

    /// Capability to run (repeatable). Default: all the manifest declares.
    ///
    /// details and media need a title id, and media also an episode id.
    /// Unless you pass --id / --episode, they use the first result of the
    /// earlier steps of the same run (a listing, then the title's episodes).
    #[arg(short = 'c', long = "capability", value_enum)]
    capabilities: Vec<Cap>,

    /// Search text (search is skipped without it unless requested explicitly)
    #[arg(short, long)]
    query: Option<String>,

    /// Page number for listings, starting at 1
    #[arg(short, long, default_value_t = 1)]
    page: u32,

    /// Content kind for genre operations (defaults to the first manifest content type)
    #[arg(long, value_enum)]
    content_kind: Option<Kind>,

    /// Source-defined genre id for genre_search
    #[arg(long)]
    genre_id: Option<String>,

    /// Title id for details / media
    #[arg(long)]
    id: Option<String>,

    /// Episode id for media
    #[arg(long)]
    episode: Option<String>,

    /// Embed page URL for resolve (as returned in a MediaSource)
    #[arg(long)]
    url: Option<String>,

    /// Request header handed to resolve, as "Name: value" (repeatable). kyx
    /// passes exactly what you give; the app only shares referer, origin,
    /// user-agent and accept-language with a resolver
    #[arg(short = 'H', long = "header", value_name = "NAME: VALUE")]
    headers: Vec<String>,

    /// Shortcut for --header "Referer: <url>"
    #[arg(long)]
    referer: Option<String>,

    /// Seconds allowed for each call
    #[arg(long, default_value_t = 30)]
    timeout: u64,

    /// Items to show per result in the summary
    #[arg(long, default_value_t = 5)]
    limit: usize,

    /// Print the full validated results as JSON instead of a summary
    #[arg(long)]
    json: bool,

    /// Re-run whenever a script or the manifest changes (folders only)
    #[arg(short, long)]
    watch: bool,
}

#[derive(Args)]
struct BundleArgs {
    /// Extension folder
    dir: PathBuf,

    /// Output file or folder (default: `<id>-<version>.zip` in the current folder)
    #[arg(short, long)]
    output: Option<PathBuf>,

    /// Skip loading the extension before bundling
    #[arg(long)]
    no_check: bool,
}

#[derive(Args)]
struct InitArgs {
    /// Folder to create
    dir: PathBuf,

    /// Extension id (default: the folder name)
    #[arg(long)]
    id: Option<String>,

    /// Display name (default: the id)
    #[arg(long)]
    name: Option<String>,

    #[arg(long, value_enum, default_value = "anime")]
    content_type: Kind,
}

fn main() -> ExitCode {
    // `kyx run x | head` closes our stdout early; exit quietly like other
    // command line tools instead of printing a panic.
    let default_hook = std::panic::take_hook();

    std::panic::set_hook(Box::new(move |info| {
        let message = info.to_string();

        if message.contains("Broken pipe") {
            std::process::exit(0);
        }

        default_hook(info);
    }));

    let cli = Cli::parse();

    let runtime = match tokio::runtime::Builder::new_current_thread()
        .enable_all()
        .build()
    {
        Ok(runtime) => runtime,
        Err(error) => {
            eprintln!("error: cannot start the async runtime: {error}");
            return ExitCode::FAILURE;
        }
    };

    match runtime.block_on(dispatch(cli.command)) {
        Ok(true) => ExitCode::SUCCESS,
        Ok(false) => ExitCode::FAILURE,
        Err(message) => {
            eprintln!("error: {message}");
            ExitCode::FAILURE
        }
    }
}

/// `Ok(true)` means everything passed; `Ok(false)` that something was reported
/// as failed (exit code 1); `Err` that the command could not run at all.
async fn dispatch(command: Command) -> Result<bool, String> {
    match command {
        Command::Run(args) => run(args).await,
        Command::Check { path } => check(&path).await,
        Command::Bundle(args) => bundle(args).await,
        Command::Init(args) => init(args).map(|()| true),
        Command::Media {
            command: MediaCommand::Resolve(args),
        } => media_resolve(args).await,
    }
}

// ---------------------------------------------------------------------------
// Loading
// ---------------------------------------------------------------------------

/// A scratch folder removed on drop (used to unpack zips).
struct TempDir(PathBuf);

impl TempDir {
    fn new() -> std::io::Result<Self> {
        let nanos = SystemTime::now()
            .duration_since(SystemTime::UNIX_EPOCH)
            .map_or(0, |d| d.as_nanos());
        let path = std::env::temp_dir().join(format!("kyx-cli-{}-{nanos}", std::process::id()));

        fs::create_dir_all(&path)?;

        Ok(Self(path))
    }
}

impl Drop for TempDir {
    fn drop(&mut self) {
        let _ = fs::remove_dir_all(&self.0);
    }
}

struct Loaded {
    /// Folder holding the extension's files (the original, or an unpacked zip).
    dir: PathBuf,
    source: Source,
    _temp: Option<TempDir>,
}

fn load(path: &Path) -> Result<Loaded, String> {
    if path.is_dir() {
        let source = Source::from_dir(path).map_err(|e| e.to_string())?;

        return Ok(Loaded {
            dir: path.to_path_buf(),
            source,
            _temp: None,
        });
    }

    if !path.is_file() {
        return Err(format!("'{}' is not a folder or a file", path.display()));
    }

    let bytes = fs::read(path).map_err(|e| format!("cannot read '{}': {e}", path.display()))?;
    let mut package = Package::open(bytes).map_err(|e| e.to_string())?;
    let temp = TempDir::new().map_err(|e| e.to_string())?;
    let dir = temp.0.join("extension");

    package.extract_to(&dir).map_err(|e| e.to_string())?;

    let source = Source::from_dir(&dir).map_err(|e| e.to_string())?;

    Ok(Loaded {
        dir,
        source,
        _temp: Some(temp),
    })
}

/// The files that make up an extension: `manifest.json` and every script,
/// by `/`-separated relative path. Hidden entries and `node_modules` are left
/// out.
fn collect_files(dir: &Path) -> Result<BTreeMap<String, PathBuf>, String> {
    fn walk(dir: &Path, prefix: &str, out: &mut BTreeMap<String, PathBuf>) -> std::io::Result<()> {
        for entry in fs::read_dir(dir)? {
            let entry = entry?;
            let name = entry.file_name().to_string_lossy().into_owned();

            if name.starts_with('.') || name == "node_modules" {
                continue;
            }

            let relative = format!("{prefix}{name}");
            let kind = entry.file_type()?;

            if kind.is_dir() {
                walk(&entry.path(), &format!("{relative}/"), out)?;
            } else if kind.is_file()
                && (name.ends_with(".js") || name.ends_with(".mjs") || relative == "manifest.json")
            {
                out.insert(relative, entry.path());
            }
        }

        Ok(())
    }

    let mut files = BTreeMap::new();

    walk(dir, "", &mut files).map_err(|e| format!("cannot read '{}': {e}", dir.display()))?;

    Ok(files)
}

// ---------------------------------------------------------------------------
// run
// ---------------------------------------------------------------------------

async fn run(args: RunArgs) -> Result<bool, String> {
    if !args.watch {
        return run_once(&args).await;
    }

    if !args.path.is_dir() {
        return Err("--watch needs an extension folder, not a zip".into());
    }

    loop {
        let before = fingerprint(&args.path);

        // Clear the screen so only the latest run is visible.
        print!("\x1b[2J\x1b[H");

        if let Err(message) = run_once(&args).await {
            println!("✗ {message}");
        }

        println!("\nwatching for changes (Ctrl-C to stop)...");
        let _ = std::io::stdout().flush();

        while fingerprint(&args.path) == before {
            tokio::time::sleep(Duration::from_millis(400)).await;
        }
    }
}

fn fingerprint(dir: &Path) -> Vec<(String, Option<SystemTime>, u64)> {
    collect_files(dir)
        .unwrap_or_default()
        .into_iter()
        .map(|(name, path)| {
            let meta = fs::metadata(path).ok();

            (
                name,
                meta.as_ref().and_then(|m| m.modified().ok()),
                meta.map_or(0, |m| m.len()),
            )
        })
        .collect()
}

async fn run_once(args: &RunArgs) -> Result<bool, String> {
    let loaded = load(&args.path)?;
    let manifest = &loaded.source.manifest;

    let content_types = manifest
        .content_types
        .iter()
        .map(|content_type| match content_type {
            ContentType::Anime => "anime",
            ContentType::Manga => "manga",
        })
        .collect::<Vec<_>>()
        .join(", ");

    println!(
        "{} v{}  [{}, {}]",
        manifest.name, manifest.version, manifest.id, content_types,
    );

    let origins = if manifest.allowed_origins.is_empty() {
        "no network access".to_string()
    } else {
        manifest.allowed_origins.join(", ")
    };
    println!("origins: {origins}\n");

    let extension = Extension::start(loaded.source.clone())
        .await
        .map_err(|e| format!("the extension failed to load: {e}"))?;

    let explicit = !args.capabilities.is_empty();
    let requested: Vec<Capability> = args.capabilities.iter().map(|&c| c.into()).collect();
    let timeout = Duration::from_secs(args.timeout.max(1));
    let genre_content_kind = args.content_kind.map_or_else(
        || match manifest.content_types[0] {
            ContentType::Anime => "anime",
            ContentType::Manga => "manga",
        },
        |kind| match kind {
            Kind::Anime => "anime",
            Kind::Manga => "manga",
        },
    );

    let mut all_ok = true;
    let mut content_id = args.id.clone();
    let mut episode_id = args.episode.clone();

    let resolve_headers = parse_headers(args.referer.as_deref(), &args.headers)?;

    for capability in ALL_CAPABILITIES {
        let selected = if explicit {
            requested.contains(&capability)
        } else {
            manifest.capabilities.contains(&capability)
        };

        if !selected {
            continue;
        }

        let name = capability.export_name();

        // Build the argument, or explain why this step cannot run.
        let call_args = match capability {
            Capability::Ongoing
            | Capability::Complete
            | Capability::Trending
            | Capability::Upcoming => Ok(json!({ "page": args.page })),
            Capability::Search => args
                .query
                .as_ref()
                .map(|query| json!({ "query": query, "page": args.page }))
                .ok_or("pass --query to run it"),
            Capability::Genres => Ok(json!({ "content_kind": genre_content_kind })),
            Capability::GenreSearch => args
                .genre_id
                .as_ref()
                .map(|genre_id| {
                    json!({
                        "genre_id": genre_id,
                        "content_kind": genre_content_kind,
                        "page": args.page,
                    })
                })
                .ok_or("pass --genre-id to run it"),
            Capability::Details => content_id
                .as_ref()
                .map(|id| json!({ "id": id }))
                .ok_or("needs a title id: pass --id, or also run a listing"),
            Capability::Media => match (&content_id, &episode_id) {
                (Some(media), Some(episode)) => {
                    Ok(json!({ "content_id": media, "episode_id": episode }))
                }
                _ => Err(
                    "needs a title and episode id: pass --id and --episode, or also run details",
                ),
            },
            Capability::Resolve => args
                .url
                .as_ref()
                .map(|url| json!({ "url": url, "headers": resolve_headers }))
                .ok_or("pass --url (the embed page) to run it"),
        };

        let call_args = match call_args {
            Ok(value) => value,
            Err(reason) if explicit => {
                println!("✗ {name:<9} {reason}");
                all_ok = false;
                continue;
            }
            Err(reason) => {
                println!("- {name:<9} skipped: {reason}");
                continue;
            }
        };

        match capability {
            Capability::Ongoing
            | Capability::Complete
            | Capability::Trending
            | Capability::Upcoming
            | Capability::Search
            | Capability::GenreSearch => {
                let (result, took) =
                    invoke::<Page<ContentSummary>>(&extension, capability, call_args, timeout)
                        .await;

                match result {
                    Ok(page) => {
                        show_page(name, took, &page, args);

                        if content_id.is_none()
                            && let Some(first) = page.items.first()
                        {
                            println!(
                                "  using '{}' ({}) for the next steps",
                                first.id, first.title
                            );
                            content_id = Some(first.id.clone());
                        }
                    }
                    Err(error) => all_ok &= report_failure(name, took, &error),
                }
            }
            Capability::Genres => {
                let (result, took) =
                    invoke::<Vec<Genre>>(&extension, capability, call_args, timeout).await;

                match result {
                    Ok(genres) => print_json(&genres),
                    Err(error) => all_ok &= report_failure(name, took, &error),
                }
            }
            Capability::Details => {
                let (result, took) =
                    invoke::<ContentDetails>(&extension, capability, call_args, timeout).await;

                match result {
                    Ok(details) => {
                        show_details(name, took, &details, args);

                        if episode_id.is_none()
                            && let Some(first) = details.episodes.first()
                        {
                            println!("  using episode '{}' for the next steps", first.id);
                            episode_id = Some(first.id.clone());
                        }
                    }
                    Err(error) => all_ok &= report_failure(name, took, &error),
                }
            }
            Capability::Media => {
                let (result, took) =
                    invoke::<Vec<MediaSource>>(&extension, capability, call_args, timeout).await;

                match result {
                    Ok(sources) => show_sources(name, took, &sources, args),
                    Err(error) => all_ok &= report_failure(name, took, &error),
                }
            }
            Capability::Resolve => {
                let (result, took) =
                    invoke::<Option<MediaSource>>(&extension, capability, call_args, timeout).await;

                match result {
                    Ok(Some(stream)) if args.json => print_json(&stream),
                    Ok(Some(stream)) => show_sources(name, took, &[stream], args),
                    Ok(None) if args.json => print_json(&Value::Null),
                    Ok(None) => {
                        println!("✓ {name:<9} declined: the extension returned null  ({took:.0?})")
                    }
                    Err(error) => all_ok &= report_failure(name, took, &error),
                }
            }
        }

        println!();
    }

    Ok(all_ok)
}

async fn invoke<T: DeserializeOwned>(
    extension: &Extension,
    capability: Capability,
    args: Value,
    timeout: Duration,
) -> (Result<T, Error>, Duration) {
    let started = Instant::now();
    let result = extension.call::<T>(capability, args, timeout).await;

    (result, started.elapsed())
}

/// Returns `false` so callers can fold it into their overall status.
fn report_failure(name: &str, took: Duration, error: &Error) -> bool {
    println!("✗ {name:<9} {error}  ({took:.0?})");

    false
}

fn print_json<T: Serialize>(value: &T) {
    match serde_json::to_string_pretty(value) {
        Ok(text) => println!("{text}"),
        Err(error) => println!("(cannot print: {error})"),
    }
}

fn clip(text: &str, max: usize) -> String {
    let flat: String = text.split_whitespace().collect::<Vec<_>>().join(" ");

    if flat.chars().count() <= max {
        return flat;
    }

    let mut short: String = flat.chars().take(max).collect();
    short.push('…');
    short
}

fn show_page(name: &str, took: Duration, page: &Page<ContentSummary>, args: &RunArgs) {
    if args.json {
        return print_json(page);
    }

    let warning = if page.items.is_empty() {
        "  ⚠ no items"
    } else {
        ""
    };

    println!(
        "✓ {name:<9} {} items, has_next={}{warning}  ({took:.0?})",
        page.items.len(),
        page.has_next
    );

    for item in page.items.iter().take(args.limit) {
        println!("    • [{}] {}", item.id, clip(&item.title, 80));

        if item.poster.as_ref().or(item.cover.as_ref()).is_none() {
            println!("        ⚠ no poster");
        }
    }

    if page.items.len() > args.limit {
        println!(
            "    … {} more (--limit, or --json for everything)",
            page.items.len() - args.limit
        );
    }
}

fn show_details(name: &str, took: Duration, details: &ContentDetails, args: &RunArgs) {
    if args.json {
        return print_json(details);
    }

    println!("✓ {name:<9} {}  ({took:.0?})", clip(&details.title, 80));
    println!("    id: {}", details.id);
    println!(
        "    status: {}",
        details.status.as_deref().unwrap_or("(none)")
    );
    println!(
        "    genres: {}",
        if details.genres.is_empty() {
            "(none)".into()
        } else {
            details.genres.join(", ")
        }
    );

    match &details.description {
        Some(text) => println!("    description: {}", clip(text, 160)),
        None => println!("    description: (none)"),
    }

    show_episodes(&details.episodes, args);
}

fn show_episodes(episodes: &[Episode], args: &RunArgs) {
    if episodes.is_empty() {
        return println!("    episodes: (none)  ⚠ no episodes");
    }

    println!("    episodes: {}", episodes.len());

    for episode in episodes.iter().take(args.limit) {
        let number = episode.number.map_or(String::new(), |n| format!("#{n} "));
        let title = episode.title.as_deref().unwrap_or("");

        println!("      • {number}[{}] {}", episode.id, clip(title, 70));
    }

    if episodes.len() > args.limit {
        println!("      … {} more", episodes.len() - args.limit);
    }
}

fn show_sources(name: &str, took: Duration, sources: &[MediaSource], args: &RunArgs) {
    if args.json {
        return print_json(&sources);
    }

    let warning = if sources.is_empty() {
        "  ⚠ no sources"
    } else {
        ""
    };

    println!(
        "✓ {name:<9} {} sources{warning}  ({took:.0?})",
        sources.len()
    );

    for source in sources.iter().take(args.limit) {
        let label = source.label.as_deref().unwrap_or("(no label)");
        let headers = if source.headers.is_empty() {
            String::new()
        } else {
            format!(
                "  headers: {}",
                source
                    .headers
                    .keys()
                    .cloned()
                    .collect::<Vec<_>>()
                    .join(", ")
            )
        };

        let format = source
            .format
            .map(|format| format!("  format: {}", stream_format_name(format)))
            .unwrap_or_default();

        println!("    • {label}: {}{headers}{format}", clip(&source.url, 100));
    }

    if sources.len() > args.limit {
        println!("    … {} more", sources.len() - args.limit);
    }
}

fn stream_format_name(format: StreamFormat) -> &'static str {
    match format {
        StreamFormat::Hls => "hls",
        StreamFormat::Dash => "dash",
        StreamFormat::Mp4 => "mp4",
        StreamFormat::Webm => "webm",
    }
}

// ---------------------------------------------------------------------------
// check
// ---------------------------------------------------------------------------

async fn check(path: &Path) -> Result<bool, String> {
    let loaded = load(path)?;
    let manifest = &loaded.source.manifest;

    println!(
        "✓ manifest is valid: {} v{} [{}]",
        manifest.name, manifest.version, manifest.id
    );

    Extension::start(loaded.source.clone())
        .await
        .map_err(|e| format!("the extension failed to load: {e}"))?;

    println!(
        "✓ script loads and exports {} capabilit{}",
        manifest.capabilities.len(),
        if manifest.capabilities.len() == 1 {
            "y"
        } else {
            "ies"
        }
    );

    let warnings = lint(&loaded)?;

    for warning in &warnings {
        println!("⚠ {warning}");
    }

    if warnings.is_empty() {
        println!("✓ no problems found");
    }

    Ok(true)
}

/// Cheap text checks for mistakes that otherwise only show up at runtime.
fn lint(loaded: &Loaded) -> Result<Vec<String>, String> {
    let manifest = &loaded.source.manifest;
    let mut warnings = Vec::new();

    if manifest.capabilities.is_empty() {
        warnings.push(
            "the manifest declares no capabilities, so the app can do nothing with it".to_string(),
        );
    }

    let allowed = manifest.origins().map_err(|e| e.to_string())?;

    for (name, path) in collect_files(&loaded.dir)? {
        if name == "manifest.json" {
            continue;
        }

        let text = fs::read_to_string(&path).map_err(|e| format!("cannot read '{name}': {e}"))?;
        let text = strip_comment_lines(&text);

        for call in ["fetch", "setTimeout", "setInterval", "require"] {
            if has_call(&text, call) {
                warnings.push(format!(
                    "{name}: '{call}(' is not available in the extension runtime{}",
                    if call == "fetch" {
                        " (use `new Http(...)`)"
                    } else {
                        ""
                    }
                ));
            }
        }

        for literal in http_urls(&text) {
            let Ok(url) = reqwest::Url::parse(&literal) else {
                continue;
            };
            let origin = url.origin().ascii_serialization();

            if !allowed.contains(&origin) {
                warnings.push(format!(
                    "{name}: `new Http(\"{literal}\")` will throw: '{origin}' is not in allowed_origins"
                ));
            }
        }
    }

    Ok(warnings)
}

/// Drops lines that are only a comment, so examples in comments do not warn.
fn strip_comment_lines(text: &str) -> String {
    text.lines()
        .filter(|line| {
            let line = line.trim_start();

            !(line.starts_with("//") || line.starts_with("/*") || line.starts_with('*'))
        })
        .collect::<Vec<_>>()
        .join("\n")
}

fn is_ident(c: char) -> bool {
    c.is_alphanumeric() || c == '_' || c == '$'
}

/// `name(` used as a free function (not `obj.name(` or `myname(`).
fn has_call(text: &str, name: &str) -> bool {
    text.match_indices(name).any(|(at, _)| {
        let before = text[..at].chars().next_back();
        let after = text[at + name.len()..].trim_start().chars().next();

        before.is_none_or(|c| !is_ident(c) && c != '.') && after == Some('(')
    })
}

/// String literals passed to `new Http(`.
fn http_urls(text: &str) -> Vec<String> {
    let mut urls = Vec::new();

    for (at, matched) in text.match_indices("new Http(") {
        let rest = text[at + matched.len()..].trim_start();
        let Some(quote) = rest
            .chars()
            .next()
            .filter(|c| matches!(c, '"' | '\'' | '`'))
        else {
            continue;
        };
        let body = &rest[1..];

        if let Some(end) = body.find(quote) {
            let literal = &body[..end];

            if !literal.contains("${") {
                urls.push(literal.to_string());
            }
        }
    }

    urls
}

// ---------------------------------------------------------------------------
// bundle
// ---------------------------------------------------------------------------

async fn bundle(args: BundleArgs) -> Result<bool, String> {
    use zip::write::SimpleFileOptions;

    if !args.dir.is_dir() {
        return Err(format!("'{}' is not a folder", args.dir.display()));
    }

    let loaded = load(&args.dir)?;
    let manifest = loaded.source.manifest.clone();

    if !args.no_check {
        Extension::start(loaded.source.clone())
            .await
            .map_err(|e| format!("not bundling, the extension failed to load: {e}"))?;

        for warning in lint(&loaded)? {
            println!("⚠ {warning}");
        }
    }

    let file_name = format!("{}-{}.zip", manifest.id, manifest.version);
    let output = match args.output {
        Some(path) if path.is_dir() || path.to_string_lossy().ends_with(['/', '\\']) => {
            path.join(file_name)
        }
        Some(path) => path,
        None => PathBuf::from(file_name),
    };

    if let Some(parent) = output.parent().filter(|p| !p.as_os_str().is_empty()) {
        fs::create_dir_all(parent).map_err(|e| e.to_string())?;
    }

    // manifest.json first, then scripts in name order. A fixed timestamp makes
    // the same sources always produce the same bytes.
    let files = collect_files(&args.dir)?;
    let options = SimpleFileOptions::default()
        .compression_method(zip::CompressionMethod::Deflated)
        .last_modified_time(zip::DateTime::default())
        .unix_permissions(0o644);

    let mut writer = zip::ZipWriter::new(std::io::Cursor::new(Vec::new()));
    let ordered = files
        .iter()
        .filter(|(name, _)| name.as_str() == "manifest.json")
        .chain(
            files
                .iter()
                .filter(|(name, _)| name.as_str() != "manifest.json"),
        );

    for (name, path) in ordered {
        let bytes = fs::read(path).map_err(|e| format!("cannot read '{name}': {e}"))?;

        writer
            .start_file(name.as_str(), options)
            .map_err(|e| e.to_string())?;
        writer.write_all(&bytes).map_err(|e| e.to_string())?;
    }

    let bytes = writer.finish().map_err(|e| e.to_string())?.into_inner();

    fs::write(&output, &bytes).map_err(|e| format!("cannot write '{}': {e}", output.display()))?;

    // Prove the result installs: open it the way the app does and load it.
    let verified = verify_zip(&output).await;

    if let Err(message) = verified {
        let _ = fs::remove_file(&output);

        return Err(format!(
            "the zip did not pass verification, so it was removed: {message}"
        ));
    }

    println!(
        "✓ bundled {} file{} ({:.1} KiB) -> {}",
        files.len(),
        if files.len() == 1 { "" } else { "s" },
        bytes.len() as f64 / 1024.0,
        output.display()
    );

    for name in files.keys() {
        println!("    {name}");
    }

    Ok(true)
}

async fn verify_zip(path: &Path) -> Result<(), String> {
    let loaded = load(path)?;

    Extension::start(loaded.source.clone())
        .await
        .map(|_| ())
        .map_err(|e| e.to_string())
}

// ---------------------------------------------------------------------------
// init
// ---------------------------------------------------------------------------

/// Files `init` creates, embedded at build time from `templates/` (edit those
/// files, not this list, to change what new extensions look like). `{{id}}`,
/// `{{name}}` and `{{content_type}}` are replaced in every file.
///
/// Only `manifest.json` and the scripts are bundled; everything else here is
/// for development (see `collect_files`).
const TEMPLATE_FILES: &[(&str, &str)] = &[
    (
        "manifest.json",
        include_str!("../../templates/manifest.json"),
    ),
    ("index.js", include_str!("../../templates/index.js")),
    (
        "jsconfig.json",
        include_str!("../../templates/jsconfig.json"),
    ),
    (
        "types/kyounime.d.ts",
        include_str!("../../templates/types/kyounime.d.ts"),
    ),
    (
        "types/extension.d.ts",
        include_str!("../../templates/types/extension.d.ts"),
    ),
    (
        "types/api.d.ts",
        include_str!("../../templates/types/api.d.ts"),
    ),
];

/// Escapes `text` for use inside a JSON string (without the quotes).
fn json_escape(text: &str) -> String {
    let quoted = serde_json::to_string(text).unwrap_or_default();

    quoted.trim_matches('"').to_string()
}

fn init(args: InitArgs) -> Result<(), String> {
    let folder_name = args
        .dir
        .file_name()
        .map(|n| n.to_string_lossy().to_lowercase())
        .unwrap_or_default();

    let id = args.id.unwrap_or(folder_name);

    if !is_valid_id(&id) {
        return Err(format!(
            "'{id}' is not a valid id: use lowercase letters, digits, '.', '_' or '-' (pass --id)"
        ));
    }

    if args.dir.exists()
        && fs::read_dir(&args.dir)
            .map_err(|e| e.to_string())?
            .next()
            .is_some()
    {
        return Err(format!(
            "'{}' already exists and is not empty",
            args.dir.display()
        ));
    }

    fs::create_dir_all(&args.dir).map_err(|e| e.to_string())?;

    let name = args.name.unwrap_or_else(|| id.clone());
    let content_type = match args.content_type {
        Kind::Anime => "anime",
        Kind::Manga => "manga",
    };

    for (relative, template) in TEMPLATE_FILES {
        let content = template
            .replace("{{id}}", &id)
            .replace("{{name}}", &json_escape(&name))
            .replace("{{content_type}}", content_type);
        let path = args.dir.join(relative);

        if let Some(parent) = path.parent() {
            fs::create_dir_all(parent).map_err(|e| e.to_string())?;
        }

        fs::write(&path, content).map_err(|e| format!("cannot write '{}': {e}", path.display()))?;
    }

    println!("✓ created {}", args.dir.display());
    for (relative, _) in TEMPLATE_FILES {
        println!("    {relative}");
    }

    println!("  next: kyx run {} --query test", args.dir.display());

    Ok(())
}

// ---------------------------------------------------------------------------
// media resolve
// ---------------------------------------------------------------------------

/// Headers from `--referer` and repeated `--header "Name: value"` options.
fn parse_headers(
    referer: Option<&str>,
    raw_headers: &[String],
) -> Result<BTreeMap<String, String>, String> {
    let mut headers = BTreeMap::new();

    if let Some(referer) = referer {
        headers.insert("referer".to_string(), referer.to_string());
    }

    for raw in raw_headers {
        let (name, value) = raw
            .split_once(':')
            .ok_or_else(|| format!("invalid header '{raw}': expected \"Name: value\""))?;
        let name = name.trim().to_ascii_lowercase();

        if name.is_empty() {
            return Err(format!("invalid header '{raw}': empty name"));
        }

        headers.insert(name, value.trim().to_string());
    }

    Ok(headers)
}

async fn media_resolve(args: ResolveArgs) -> Result<bool, String> {
    let headers = parse_headers(args.referer.as_deref(), &args.headers)?;

    let reference = MediaReference {
        url: args.url,
        label: None,
        headers,
        format: None,
    };

    let registry = MediaResolverRegistry::default();
    let provider = provider_name(&registry, &reference);

    let started = Instant::now();
    let outcome = registry.resolve(&reference).await;
    let took = started.elapsed();

    if args.json {
        let value = match &outcome {
            Ok(media) => json!({
                "provider": provider,
                "status": "resolved",
                "format": format_name(media.format),
                "url": media.url,
                "headers": media.headers,
                "resolution_ms": took.as_millis() as u64,
            }),
            Err(error) => json!({
                "provider": provider,
                "status": "failed",
                "error": error.to_string(),
                "resolution_ms": took.as_millis() as u64,
            }),
        };
        print_json(&value);
    } else {
        print!("{}", render_resolution(&provider, &outcome, took));
    }

    Ok(outcome.is_ok())
}

/// Display name of what handles `reference`: "Direct", the resolver that
/// claims the page, or "Unknown".
fn provider_name(registry: &MediaResolverRegistry, reference: &MediaReference) -> String {
    match classify(reference) {
        Ok(MediaSourceKind::Direct(_)) => "Direct".to_string(),
        Ok(MediaSourceKind::Embed) => registry
            .resolver_for(reference)
            .map(capitalize)
            .unwrap_or_else(|| "Unknown".to_string()),
        Err(_) => "Unknown".to_string(),
    }
}

fn capitalize(name: &str) -> String {
    let mut chars = name.chars();

    match chars.next() {
        Some(first) => first.to_uppercase().chain(chars).collect(),
        None => String::new(),
    }
}

fn format_name(format: MediaFormat) -> &'static str {
    match format {
        MediaFormat::Hls => "HLS",
        MediaFormat::Dash => "DASH",
        MediaFormat::Mp4 => "MP4",
        MediaFormat::Webm => "WebM",
        MediaFormat::Unknown => "Unknown",
    }
}

/// `user-agent` -> `User-Agent`.
fn display_header(name: &str) -> String {
    name.split('-')
        .map(|part| {
            let mut chars = part.chars();
            match chars.next() {
                Some(first) => first.to_uppercase().chain(chars).collect(),
                None => String::new(),
            }
        })
        .collect::<Vec<String>>()
        .join("-")
}

fn render_resolution(
    provider: &str,
    outcome: &Result<ResolvedMedia, rust_lib_kyounime::media::MediaResolveError>,
    took: Duration,
) -> String {
    use std::fmt::Write as _;

    let mut out = String::from("Media Resolver\n\n");
    let _ = writeln!(out, "Provider: {provider}");

    match outcome {
        Ok(media) => {
            let _ = writeln!(out, "Status:   Resolved\n");
            let _ = writeln!(out, "Format:   {}", format_name(media.format));
            let _ = writeln!(out, "URL:      {}", media.url);

            if !media.headers.is_empty() {
                let rows: Vec<(String, &String)> = media
                    .headers
                    .iter()
                    .map(|(name, value)| (format!("{}:", display_header(name)), value))
                    .collect();
                let width = rows.iter().map(|(name, _)| name.len()).max().unwrap_or(0);

                let _ = writeln!(out, "\nHeaders:");
                for (name, value) in rows {
                    let _ = writeln!(out, "  {name:<width$} {value}");
                }
            }
        }
        Err(error) => {
            let _ = writeln!(out, "Status:   Failed\n");
            let _ = writeln!(out, "Error:    {error}");
        }
    }

    let _ = writeln!(out, "\nResolution time: {:.2}s", took.as_secs_f64());
    out
}

#[cfg(test)]
mod media_tests {
    use super::*;
    use rust_lib_kyounime::media::MediaResolveError;

    fn resolved() -> ResolvedMedia {
        ResolvedMedia {
            url: "https://cdn.example/video.m3u8".into(),
            label: None,
            headers: BTreeMap::from([
                ("referer".into(), "https://odvidhide.com/embed/x".into()),
                ("origin".into(), "https://odvidhide.com".into()),
                ("user-agent".into(), "Mozilla/5.0".into()),
            ]),
            format: MediaFormat::Hls,
        }
    }

    #[test]
    fn renders_the_documented_layout() {
        let text = render_resolution("Vidhide", &Ok(resolved()), Duration::from_millis(1240));

        assert_eq!(
            text,
            "Media Resolver\n\n\
             Provider: Vidhide\n\
             Status:   Resolved\n\n\
             Format:   HLS\n\
             URL:      https://cdn.example/video.m3u8\n\n\
             Headers:\n\
             \x20 Origin:     https://odvidhide.com\n\
             \x20 Referer:    https://odvidhide.com/embed/x\n\
             \x20 User-Agent: Mozilla/5.0\n\n\
             Resolution time: 1.24s\n"
        );
    }

    #[test]
    fn renders_failures() {
        let text = render_resolution(
            "Vidhide",
            &Err(MediaResolveError::StreamNotFound),
            Duration::from_millis(50),
        );

        assert!(text.contains("Status:   Failed"));
        assert!(text.contains("Error:    could not find a playable source"));
        assert!(!text.contains("Headers:"));
        assert!(text.ends_with("Resolution time: 0.05s\n"));
    }

    #[test]
    fn capitalizes_header_names() {
        assert_eq!(display_header("user-agent"), "User-Agent");
        assert_eq!(display_header("referer"), "Referer");
        assert_eq!(display_header("x-forwarded-for"), "X-Forwarded-For");
    }

    #[test]
    fn names_providers() {
        let registry = MediaResolverRegistry::default();
        let reference = |url: &str| MediaReference {
            url: url.into(),
            label: None,
            headers: BTreeMap::new(),
            format: None,
        };

        assert_eq!(
            provider_name(&registry, &reference("https://odvidhide.com/embed/a")),
            "Vidhide"
        );
        assert_eq!(
            provider_name(&registry, &reference("https://x.test/v.mp4")),
            "Direct"
        );
        assert_eq!(
            provider_name(&registry, &reference("https://x.test/embed")),
            "Unknown"
        );
        assert_eq!(provider_name(&registry, &reference("nonsense")), "Unknown");
    }
}
