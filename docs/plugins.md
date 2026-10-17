# Embedded JavaScript plugins (MVP)

## Layout and contract
Installed plugins live in the app-private `plugins/<id>/` directory and contain `manifest.json` plus `index.js`. The manifest declares `id`, `name`, semantic `version`, `apiVersion: 1`, and `entry: "index.js"`.

A plugin is a classic JavaScript script, not an ES module. It must define `globalThis.getCatalog()` and return a JSON-compatible array. Each item requires string `id` and `title`; optional fields are `description` and HTTP(S) `posterUrl`. The example is bundled in assets and copied into app-private storage by **Install example plugin**; bundled assets are never executed directly.

## Lifecycle
Install copies the example; discovery scans manifests; execution re-validates the manifest and checks the entry exists and is no larger than 1 MiB; QuickJS executes the script and invokes `getCatalog()`; the response is validated and mapped to Dart models before rendering.

## Security and limitations
Each run gets a fresh QuickJS engine on a background isolate with a 2-second synchronous execution interrupt, 32 MiB JS heap, and 512 KiB stack. XHR/fetch are disabled and the host exposes only a frozen `pluginHost.apiVersion` object. No filesystem, credentials, native Dart callbacks, or unrestricted native APIs are exposed. These measures limit accidental resource exhaustion but are not OS-level isolation against engine vulnerabilities. ES modules, remote repositories, npm, scraping, playback, and manga are out of scope.
