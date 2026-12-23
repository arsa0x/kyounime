# Core architecture

The Rust crate `rust_lib_kyounime` contains the extension engine
(`src/extension/`), the Flutter-facing API (`src/api/`) and the development CLI
(`src/bin/main.rs`, feature `cli`).

```
src/
├── api                 what flutter_rust_bridge exposes to Dart
│   ├── extensions.rs   functions
│   ├── media.rs        media resolution API
│   ├── mod.rs
│   └── types.rs        plain structs/enums that become Dart classes
├── bin
│   └── main.rs         the CLI
├── extension           the engine; knows nothing about Flutter
│   ├── api             what scripts can call: http.rs, html.rs, selector.rs
│   │   ├── html.rs
│   │   ├── http.rs
│   │   ├── mod.rs
│   │   └── selector.rs
│   ├── error.rs        extension and source errors
│   ├── image_headers.rs manifest image-header rules, validation and resolution
│   ├── manager.rs      registry, lazy runtimes, install, search_all
│   ├── manifest.rs     manifest parsing and validation
│   ├── models.rs       result types and their validation
│   ├── mod.rs          extension engine module
│   ├── package.rs      safe zip reading
│   └── runtime.rs      QuickJS setup, limits, origin policy
├── frb_generated.rs    generated, do not edit
├── lib.rs
└── utils               the utilities
    ├── convert.rs      core types <-> api types, errors
    ├── files.rs        size-checked package reading
    ├── mod.rs
    ├── send_check.rs   compile-time proof that every async API future is Send
    ├── state.rs        the process-wide manager (idempotent init)
    └── streaming.rs    "search all" glue
```

Keep Flutter-specific code out of `extension/`, and keep helper modules out of
`api/`: codegen parses everything under `api/` and tries to expose it.

## How a call works

1. Dart calls e.g. `fetchOngoing(extensionId, page)`.
2. The `ExtensionManager` looks the extension up in its **registry**
   (manifests only, cheap) and checks it declares the capability.
3. If no live runtime exists, it reads the extension's folder and starts one
   (see below), evicting the least recently used if too many are running.
4. The call goes over a channel to the extension's **worker thread**, which
   runs `ongoing(args)` in QuickJS and serializes the result to JSON.
5. The JSON is size-checked and deserialized into the strongly typed result
   (`Page<MediaSummary>` …). Wrong shape → `InvalidResult`.
6. The result is converted to the Dart-facing type and returned.

### One thread per extension

QuickJS is single-threaded, so each live extension owns an OS thread with a
current-thread tokio runtime, a QuickJS runtime and its own context. Extensions
cannot see or block each other. Calls to the same extension are queued
(depth 32).

### Timeouts and the watchdog

Each call has a deadline. The interpreter polls an interrupt handler, so
`while(true){}` is stopped; time spent awaiting I/O is covered by a
`tokio::time::timeout` around the call. When a call times out the worker is
**retired** (a stuck script cannot be resumed safely) and a fresh one is
started on the next call. The caller waits a small grace period beyond the
deadline before giving up on an unresponsive worker.

### Image loading

Cover and chapter/page images are fetched and decoded by Flutter, not Rust.
The extension manifest may declare `image_headers` rules for image hosts.
Those rules remain inside the Rust manifest registry and are not copied into
`ExtensionInfo`.

Before loading an extension-owned image, Flutter calls the synchronous
`resolveImageHeaders(extensionId, imageUrl)` API. Rust validates the URL,
matches the manifest rules against its host and returns only the resulting
`Map<String, String>`. This resolver does not download images and does not
return image bytes; image data never crosses FRB.

Flutter's `ExtensionImageProvider` performs the HTTP request and image
decoding. It handles redirects manually (up to 5), limits downloaded image
data to 20 MiB and applies a 30-second request timeout. HTTPS-to-HTTP redirects
are rejected. For every redirect destination, Flutter asks Rust to resolve
the manifest headers again.

For manga chapter/page images, `MediaSource.headers` are supplied to the
Flutter image provider as per-image headers. They override matching manifest
headers while the request remains on its original origin. Once a redirect
leaves that origin, per-image headers are no longer sent; manifest rules are
still resolved for the new destination.

### Network policy

`Http` checks the manifest's `allowed_origins` through data stored in the
QuickJS context, when the client is constructed. Redirects are disabled so an
allowed site cannot bounce a script to another host. TLS uses bundled Mozilla
roots (`webpki-root-certs`) rather than the OS store, because the platform
verifier needs JNI initialisation that a Rust library inside a Flutter app
does not get on Android.

## The ExtensionManager

```rust
let manager = ExtensionManager::open(ManagerConfig::new(root_dir))?;
manager.install(zip_bytes).await?;
let page = manager.ongoing("otakudesu", 1).await?;
```

`ManagerConfig` defaults: `max_live = 4` running runtimes, `idle_timeout = 300 s`,
`call_timeout = 30 s`.

| Method                                                            | Purpose                                                    |
| ----------------------------------------------------------------- | ---------------------------------------------------------- |
| `list`, `list_supporting(capability, media_type)`, `get(id)`      | Registry queries (sync).                                   |
| `broken()`                                                        | Folders that failed to load, with the reason.              |
| `rescan()`                                                        | Re-read the folder (for hand-copied or edited extensions). |
| `install(bytes)` / `uninstall(id)`                                | Add, update or remove.                                     |
| `ongoing`, `trending`, `search`, `genres`, `genre_search`, `details`, `media` | Typed calls. |
| `resolver_candidates(host)`, `resolve(id, source)`                | Resolver packages: who claims a host (manifests only), and asking one to resolve an embed page. |
| `call`, `call_json`                                               | Generic call for any capability.                           |
| `search_all(query, page, media_type, options, callback)`          | Fan out a search to many sources.                          |
| `live_count`, `unload`, `unload_all`, `evict_idle`                | Memory management.                                         |

### Registry vs runtimes

The registry holds every installed extension's **manifest only**, so listing
sources is instant and costs almost no memory. Runtimes are created
**lazily** on first use and dropped by LRU (`max_live`) or idle eviction
(`evict_idle`, call it from a timer or when the app is backgrounded). This is
the "load an extension when the user opens it" model, without the UI having to
manage it.

### Install

```
zip bytes ─▶ Package::open (size/entry limits, zip-slip, symlink checks)
          ─▶ read + validate manifest
          ─▶ extract to a unique folder in <root>/.staging/
          ─▶ test-load (script evaluates, all capabilities exported)
          ─▶ move old <root>/<id>/ aside ─▶ rename staging into place ─▶ delete the old one
```

Any failure before the swap leaves the existing version untouched, and a
staging directory guard removes leftovers. Installs of the same id are
serialized with a per-id lock; installing a different id does not wait.
The result reports `previous_version` when it replaced something.

### Search across sources

`search_all` queries every extension that has `search` (optionally only
anime or manga) with a concurrency limit (default 4) and a per-source timeout
(default 15 s). It calls your callback **once per source, in completion order**,
with either that source's page or its error. One slow or failing site never
delays or fails the others. The callback returns `false` to stop early, which
cancels outstanding sources. Used from Dart through a stream.

### The online catalog

`extension/catalog.rs` lists and downloads extensions from the catalog in the
[`kyounime_extensions`](https://github.com/arsa0x/kyounime_extensions)
repository (`catalog/catalog.json`, format in that repository's
`docs/catalog.md`). All networking is done in Rust, so TLS (bundled roots),
limits and verification are identical on every platform and the UI cannot skip
them.

```
fetch_catalog ─▶ GET catalog.json (≤ 1 MiB, https, 15 s)
              ─▶ parse; malformed or too-new entries are skipped, not fatal
install_catalog_extension(id)
              ─▶ fetch catalog again and look `id` up   (the app never supplies a URL or hash)
              ─▶ api_version must be supported           (else `Incompatible`)
              ─▶ GET package (≤ 16 MiB, ≤ 5 redirects, https only, 120 s)
              ─▶ SHA-256 must equal the catalog's        (else `ChecksumMismatch`)
              ─▶ the zip's manifest id + version must equal the entry's
              ─▶ the normal staged, atomic install
```

Because the catalog pins the SHA-256 of the exact zip, the server that hosts
the file (GitHub Releases redirect to a CDN) does not have to be trusted; the
catalog is the trust root. Plain `http` is only accepted for loopback addresses
(tests and local development). A failed download or install never changes what
is installed.

`CatalogExtension` (what Dart receives) already merges install state:
`installedVersion`, `updateAvailable` (numeric `a.b.c` comparison; if either
version is not plain numeric, any difference counts) and `compatible`.

## Flutter API (`src/api/extensions.rs`, `src/api/catalog.rs`)

After `flutter_rust_bridge_codegen generate`, these appear in Dart in
camelCase. "Sync" functions return immediately; the rest return `Future`.

| Group           | Functions                                                                                                                |
| --------------- | ------------------------------------------------------------------------------------------------------------------------ |
| Setup           | `initExtensions(rootDir)`, `initExtensionsWith(config)` — call once at startup; safe to repeat (hot restart)             |
| Registry (sync) | `listExtensions()`, `listExtensionsSupporting(...)`, `getExtension(id)`, `brokenExtensions()`                            |
| Install         | `installExtension(package: Uint8List)`, `installExtensionFromFile(path)`, `uninstallExtension(id)`, `rescanExtensions()` |
| Image headers (sync) | `resolveImageHeaders(extensionId, imageUrl)` → `Map<String, String>` — matching manifest headers for that URL |
| Use             | `fetchOngoing`, `fetchTrending`, `searchExtension`, `fetchGenres`, `searchByGenre`, `fetchDetails` (includes episodes), `fetchSources`                      |
| Catalog         | `defaultCatalogUrl()` (sync), `fetchCatalog(catalogUrl?)` → `CatalogListing`, `installCatalogExtension(catalogUrl?, id)` → `InstallResult`   |
| Search all      | `searchAllExtensions(query, page, mediaKind, concurrency, timeoutSecs)` → `Stream<SourceSearchResult>`                   |
| Memory (sync)   | `evictIdleExtensions()`, `unloadAllExtensions()`, `runningExtensionCount()`                                              |

```dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await RustLib.init();
  final dir = await getApplicationSupportDirectory();
  await initExtensions(rootDir: '${dir.path}/extensions');
  runApp(const App());
}
```

### Errors

Failures throw an `ExtensionError { kind, message, extensionId }`. Branch on
`kind`, show or log `message`:

`NotInitialized`, `NotFound`, `Unsupported`, `InvalidPackage`,
`InvalidManifest`, `Io`, `Script`, `Timeout`, `InvalidResult`, `MissingExport`,
`WorkerStopped` (retry starts a fresh runtime), and for the catalog `Network`,
`InvalidCatalog`, `ChecksumMismatch`, `Incompatible`.

In `searchAllExtensions` an error is _data_: each `SourceSearchResult` has
either `page` or `error`.

### Things to know

- Cover images and chapter/page images are loaded by Flutter, not Rust.
  Manifest-declared headers are resolved by Rust for each image URL;
  `MediaSource.headers` are optional per-image overrides for chapter/page
  requests and are removed after a cross-origin redirect.
- Video playback is handled by the app's player; pass `MediaSource.headers`
  to the player when the stream requires request headers.
- Rust state survives Flutter hot restart; `init` is idempotent, but changed
  Rust code needs a full rebuild. If you see _"Content hash on Dart side is
  different from Rust side"_, delete `rust/target` and rebuild.
- After changing anything under `src/api/`, run
  `flutter_rust_bridge_codegen generate` (version must equal the
  `flutter_rust_bridge` crate version, currently `=2.13.0`).

## Build notes

- **Android/iOS** need libclang on the build machine: `rquickjs-sys` has no
  prebuilt bindings for those targets, and a target-specific dependency turns
  on its `bindgen` feature only there. Desktop builds are unaffected.
- **Release profile** lives in `Cargo.toml` of the crate being built. Do not
  set `panic = "abort"`: frb converts Rust panics into Dart exceptions, which
  needs unwinding.
- **CLI** is behind `--features cli`, so cargokit never builds it.
- All async API futures must be `Send`; `send_check.rs` fails to compile if one
  stops being so.

## Testing

```sh
cargo test                    # engine and API tests
cargo test --features cli     # also the CLI end-to-end tests
cargo clippy --features cli --all-targets
```

Highlights of what is covered: selector and HTML behaviour, manifest and
package edge cases (zip-slip, symlinks, size limits), runtime limits
(timeouts, memory, origin policy), real HTTPS against a local CA-signed server,
manager install/update/rollback, `search_all` concurrency/cancellation, API
shape, and that the JavaScript API names match the published type definitions.

## Changing the extension API

1. Update the code in `src/extension/` (and `models.rs` for result shapes).
2. Update `types/*.d.ts`; the test that compares runtime property names with
   the typings should keep passing.
3. Update `templates/` (they embed a copy of the typings) and the docs.
4. If the contract is not backward compatible, bump `SUPPORTED_API_VERSION`
   and decide how long to keep accepting the old value.
