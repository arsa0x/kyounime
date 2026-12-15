# Architecture overview

KyouNime is split into two cooperating parts:

1. A **Flutter application** that owns the user interface, navigation, feature state, and user-facing workflows.
2. A **Rust extension engine** that validates, loads, and executes JavaScript extensions in isolated QuickJS runtimes.

Flutter communicates with Rust through Flutter Rust Bridge (FRB). The extension engine does not depend on Flutter UI code.

## High-level data flow

```text
Flutter page
    │ user action
    ▼
Feature controller (Signals)
    │
    ▼
Feature gateway
    │
    ▼
ExtensionService (Dart application boundary)
    │ generated FRB API
    ▼
Rust API layer
    │
    ▼
ExtensionManager
    │
    ▼
Extension worker thread ── QuickJS runtime
    │                         │
    │                         ├── Http
    │                         └── Document / Element
    ▼
Validated Rust result
    │
    ▼
FRB → Dart model → controller signal → Flutter UI
```

The extension CLI uses the same Rust extension engine. It is useful for validating an extension independently of the Flutter UI.

## Flutter application

### Main directories

| Path | Responsibility |
| --- | --- |
| `lib/main.dart` | Initializes Flutter and the application extension service before starting the app. |
| `lib/app/` | Root application widget, theme configuration, and go_router routes. |
| `lib/core/extensions/` | Application-level extension service, error mapping, serialized mutations, workspace/editor and Playground service contracts. |
| `lib/features/anime/`, `lib/features/manga/` | Anime and manga entry pages. Shared content state lives in Content. |
| `lib/features/content/` | Content controllers, content/media gateways, models, and discovery widgets. |
| `lib/features/details/` | Content details, episodes and chapters. |
| `lib/features/sources/manager/` | Installed extension management and local ZIP installation. |
| `lib/features/sources/catalog/` | Online extension catalog and installation workflow. |
| `lib/features/sources/browse/` | Browsing content provided by an installed extension. |
| `lib/features/sources/editor/` | Editing installed extension files. |
| `lib/features/player/` | In-app media playback. |
| `lib/features/playground/` | Developer Playground controller and UI entry point. |
| `lib/features/bookmarks/`, `lib/features/settings/` | Bookmark and settings features. |
| `lib/shared/` | Reusable widgets shared across features. |
| `lib/src/rust/` | Generated FRB Dart bindings; generated output, not hand-maintained source. |

### Application startup

The current startup sequence in `lib/main.dart` is:

1. Ensure Flutter bindings are initialized.
2. Call `ExtensionService.instance.initialize()`.
3. The service initializes `RustLib`, creates an app-private `extensions/` directory, and calls the Rust extension initialization API.
4. If extension initialization fails, the error is logged and the Flutter app still starts.

The service is a process-wide singleton. Its initialization is single-flight: concurrent callers share the same pending future. A failed initialization can be retried.

### Service and feature boundaries

`ExtensionService` is the Dart boundary around generated Rust functions. It handles initialization, converts structured Rust extension errors into `ExtensionFailure`, and serializes registry mutations such as install, uninstall, and rescan.

Feature code should depend on a feature-facing gateway rather than directly invoking generated FRB functions. For example, `ContentGateway` exposes content discovery and details operations, while `MediaGateway` owns episode/chapter source discovery and media resolution.

Keep these responsibilities separate:

- **Service:** communicates with Rust and handles application-wide lifecycle/error boundaries.
- **Gateway:** exposes only the operations needed by a feature and provides an injectable seam for tests.
- **Controller:** owns Signals state, coordinates asynchronous feature operations, and exposes state to the UI.
- **Page/widget:** renders state and forwards user interactions to the controller.

The service layer must not depend on Signals or go_router.

### State and navigation

- Feature state uses the `signals` package.
- Navigation uses `go_router`.
- The main navigation shell currently contains Anime, Manga, Sources, Saved, and More.
- Content Source, Content Details, and Extension Editor are pushed routes outside the main navigation shell.

Do not introduce another state-management or routing system without first discussing the architectural tradeoff.

## Rust extension engine

The Rust crate is `rust/` (`rust_lib_kyounime`). Its major areas are:

| Path | Responsibility |
| --- | --- |
| `rust/src/api/` | Rust functions and data types exposed through FRB. |
| `rust/src/extension/manifest.rs` | Manifest parsing and validation. |
| `rust/src/extension/package.rs` | ZIP package validation and safe extraction. |
| `rust/src/extension/manager.rs` | Installed extension registry, runtime lifecycle, and capability dispatch. |
| `rust/src/extension/runtime.rs` | QuickJS setup, host APIs, execution limits, and worker execution. |
| `rust/src/extension/api/` | JavaScript-facing HTTP and HTML APIs. |
| `rust/src/bin/main.rs` | Development CLI, behind the `cli` Cargo feature. |

The Rust engine is responsible for validating extension packages, enforcing the manifest's `allowed_origins`, running scripts in QuickJS, enforcing resource limits, and validating returned data before it reaches Dart.

### Registry and runtime lifecycle

The extension registry stores extension metadata/manifests. JavaScript runtimes are created lazily when a capability is first called. The manager limits the number of live runtimes and can evict idle runtimes. Each live extension has its own worker thread and QuickJS runtime.

See [Rust core architecture](../../rust/docs/core.md) for lifecycle, timeout, networking, install, and API details.

## Extension contract

An extension declares the content types and capabilities it supports in `manifest.json`. Current capability names are:

- `ongoing`
- `trending`
- `search` (keyword search)
- `genres` and `genre_search` (optional, source-aware genre browsing)
- `details`
- `media`

The application should discover available operations from the extension's declared capabilities. It must not assume every extension supports every operation. Genre browsing is available only when both `genres` and `genre_search` are declared; a source may omit both. Genre operations receive the current content kind so Anime and Manga can expose different genre lists.

The same contract serves anime and manga. `details` returns the title together with its episodes. For manga, episodes represent chapters and media sources represent page images. For anime, episodes represent episodes and media sources represent playable media.

Detailed contracts are maintained in the [manifest reference](../../rust/docs/extensions/manifest.md) and [API reference](../../rust/docs/extensions/api-reference.md).

## Extension presentation assets

An extension may include an optional `metadata.json` alongside its runtime
manifest. The metadata's `assets` map declares packaged presentation files by
kind, using paths relative to the extension package (for example,
`"assets": { "icon": "assets/icon.png" }`). PNG and WebP are supported.

The extension builder includes the metadata and declared assets in the ZIP.
Rust's package extractor installs them with the rest of the extension directory.
Flutter resolves installed assets from that local directory through
`ExtensionService`; it validates relative paths and rejects traversal and
symlinks before returning a file.

The online catalog publishes remote asset URLs. Rust maps the catalog's
`assets.icon.url` to the existing Dart-facing catalog icon field, preserving
compatibility with the legacy top-level `icon` URL. The shared
`ExtensionIcon` widget prefers the installed local file, falls back to the
catalog's HTTPS URL, and finally shows a generic extension icon.

## Developer Playground

The Playground is a developer/debugging surface for invoking the real extension capabilities and inspecting typed results or failures. Its execution service is kept separate from the Signals-based controller so it can be tested independently.

It is not the end-user extension manager. Installing, uninstalling, and inspecting installed/broken extensions belong to the Extensions feature.

## Local persistence

The Rust core owns the local application database, schema migrations, and
persistence APIs. Flutter accesses preferences and future feature data through
`ExtensionService` and FRB; feature controllers should depend on feature-facing
stores rather than generated bindings.

The current storage decision and its tradeoffs are documented in
[ADR 0001: Local persistence architecture](decisions/0001-local-persistence.md).

## Generated code and ownership

FRB output is generated into `lib/src/rust/` and Rust-generated files. Do not edit generated files manually. The repository owner manages the `rust_builder/` and FRB generation/synchronization workflow; coordinate before making API changes that require regenerated bindings.
