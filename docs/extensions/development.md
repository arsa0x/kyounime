# Extension development

KyouNime extensions are JavaScript modules packaged as ZIP files. They declare the content types and capabilities they implement in `manifest.json`. The Rust core executes them in isolated QuickJS runtimes and validates their results before returning data to Flutter.

This page is the extension-development entry point. The detailed API and runtime contract live under `rust/docs/`.

## Development runtime testing

Use the **KYX CLI** from the KyouNime repository whenever you need to run an extension during development. KYX invokes the same Rust/QuickJS runtime used by the app, so it is the runtime-level test tool; Node.js scripts in this repository are for source checks and building packages, not for executing the extension.

Build or install KYX from a KyouNime source checkout (Rust toolchain required):

```sh
cd kyounime/rust
cargo kyx --help
cargo install --path . --features cli --bin kyx  # optional: install globally
```

Then, from this repository, run the extension directly:

```sh
kyx check extensions/otakudesu
kyx run extensions/otakudesu --capability ongoing --watch
```

Use `npm run check` for repository checks and `npm run build` for source package builds. Use `kyx run` to exercise live behavior in the actual host runtime. Since `kyx run` contacts the real website, do not run it in ordinary CI jobs unless live-site availability is the explicit test target.

## Quick start

From the repository's `rust/` directory:

```sh
cargo kyx init examples/my-source --content-type anime
```

Edit `manifest.json` to add the website origins the extension needs under `allowed_origins`, then implement the capabilities declared by the manifest in `index.js`.

Validate and run the extension:

```sh
cargo kyx check examples/my-source
cargo kyx run examples/my-source --capability ongoing
cargo kyx run examples/my-source --query example
```

Package it for installation:

```sh
cargo kyx bundle examples/my-source
```

For command syntax, chaining behavior, watch mode, and packaging details, read the [KYX CLI reference](../../rust/docs/cli.md).

## Required reading

1. [Getting started](../../rust/docs/extensions/getting-started.md) — create, implement, run, and package an extension.
2. [Manifest reference](../../rust/docs/extensions/manifest.md) — IDs, content types, capabilities, and allowed origins.
3. [API reference](../../rust/docs/extensions/api-reference.md) — function inputs, result schemas, and the `Http` / `Document` globals.
4. [Sandbox and limits](../../rust/docs/extensions/sandbox-and-limits.md) — security boundaries, resource limits, and package validation.
5. [Rust core architecture](../../rust/docs/core.md) — runtime lifecycle and how calls reach the extension worker.

## Important rules

- Declare only capabilities that the extension actually exports.
- Page numbers start at 1.
- Use the exact field names and result shapes in the API reference. JavaScript result fields use `snake_case` where specified.
- Network access is restricted to origins declared in `allowed_origins`.
- The runtime does not provide a browser engine. HTTP returns response content; HTML parsing is performed by `Document`.
- Do not assume redirects are followed automatically.
- The app displays or enables operations based on the extension's declared capabilities.
- `details` returns the title together with its `episodes`; for manga these represent chapters and `media` entries represent page images.

## Example extension

The repository includes an Otakudesu example at [rust/examples/otakudesu](../../rust/examples/otakudesu). Use it as a working reference, but keep generic extension behavior defined by the documented contract rather than copying site-specific assumptions into the app.

## Debugging

Use KYX first to isolate manifest, script-loading, scraping, and result-validation problems. Then install the newly bundled ZIP into the app and repeat the same operation there.

The CLI and app use the same Rust engine, but they are separate execution environments. In particular, rebuilding the app does not replace an extension ZIP already installed in the app's private extension directory; reinstall the updated package when testing script changes.

When the CLI succeeds but the app fails, capture the full app-side error and compare:

- Whether the app has the latest extension package installed.
- Whether the failing request passes optional arguments differently.
- Whether the app's native Rust library was rebuilt after Rust implementation changes.
- Whether the behavior depends on a platform-specific runtime or HTTP path.

Do not weaken the sandbox or widen `allowed_origins` as a debugging shortcut.
