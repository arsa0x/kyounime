# KYX CLI reference

`kyx` is the development tool for extension authors. It executes extensions through the same Rust/QuickJS engine used by the KyouNime app (runtime, limits, origin checks, and result validation), so a result here is what the app gets.

## Building and installing it

The CLI is behind the optional `cli` Cargo feature, so ordinary app builds do not compile the binary. From the KyouNime repository's `rust/` directory, the `cargo kyx` alias runs it from source. To use `kyx` from any directory, install it with `cargo install` as shown below.

```sh
cd rust
cargo kyx <command> …          # alias from rust/.cargo/config.toml
# which is shorthand for:
cargo run --features cli --bin kyx -- <command> …

cargo install --path . --features cli --bin kyx   # optional: install as `kyx`
```

Exit codes: `0` everything passed, `1` something failed or the command could
not run. Errors go to stderr, results to stdout, so it works in scripts and CI.

`<path>` below means an extension **folder** or a **.zip**.

---

## `kyx init <dir>`

Create a new extension from the templates in `rust/templates/`.

| Option                      | Default                 | Meaning                                                     |
| --------------------------- | ----------------------- | ----------------------------------------------------------- |
| `--id <id>`                 | folder name, lowercased | Manifest id (see [manifest rules](extensions/manifest.md)). |
| `--name <name>`             | the id                  | Display name.                                               |
| `--content-type anime\|manga` | `anime`                 |                                                             |

Creates `manifest.json`, `index.js` (sample data that passes `run`),
`jsconfig.json` and `types/*.d.ts` so editors type-check `index.js`. Refuses
to write into a non-empty folder.

To change what new extensions look like, edit the files in `templates/` and
rebuild; `{{id}}`, `{{name}}` and `{{content_type}}` are substituted.

## `kyx run <path> [options]`

Run capabilities and print the results.

| Option                    | Default              | Meaning                                                                                           |
| ------------------------- | -------------------- | ------------------------------------------------------------------------------------------------- |
| `-c, --capability <name>` | all declared         | Run only this one; repeat for several. One of `ongoing trending search details media`. |
| `-q, --query <text>`      | –                    | Search text.                                                                                      |
| `-p, --page <n>`          | `1`                  | Page for listings.                                                                                |
| `--id <id>`               | first listing result | Title id for `details`, `media`.                                                    |
| `--episode <id>`          | first episode        | Episode id for `media`.                                                                         |
| `--timeout <secs>`        | `30`                 | Deadline per call.                                                                                |
| `--limit <n>`             | `5`                  | Items shown per result in the summary.                                                            |
| `--json`                  | off                  | Print the full validated result as JSON instead of a summary.                                     |
| `-w, --watch`             | off                  | Re-run when `manifest.json` or a script changes (folders only). Ctrl-C stops.                     |

How steps are chosen and chained:

- Steps run in a fixed order: ongoing, trending, search, details, media.
- **Without `-c`**, every capability in the manifest runs. A step that lacks its
  input is _skipped_ (shown as `- search skipped: pass --query`) and does not
  fail the run.
- **With `-c`**, a requested step that cannot run (missing `--query`, no id)
  or is not declared in the manifest is a _failure_.
- `details` uses `--id`, otherwise the first item of the first successful
  listing; `media` also needs an episode (`--episode`, otherwise the first
  episode returned by `details`). The line `using '…' for the next steps` tells you what
  was picked.
- Results are validated like the app does, so a wrong shape shows as
  `invalid result: …`. Warnings (`⚠ no items`, `⚠ no cover`) mark data that is
  valid but suspicious.

Examples:

```sh
kyx run .                                  # everything, no search
kyx run . -q naruto                        # everything, with search
kyx run . -c search -q naruto --json       # one capability, full output
kyx run . -c genres --content-kind manga   # list Manga genres
kyx run . -c genre-search --genre-id 12 --content-kind anime
kyx run . -c media --id abc --episode abc-12
kyx run dist/site-1.0.0.zip -c ongoing     # test the exact zip you ship
kyx run . -c ongoing --watch               # edit, save, see the result
```

## `kyx check <path>`

Validate without calling any capability:

1. the manifest is valid,
2. the script loads (top level runs within 5 s) and exports every declared
   capability,
3. **lint warnings** (text based, so heuristics):
   - `fetch(`, `setTimeout(`, `setInterval(`, `require(` used (not available);
   - `new Http("…")` with a literal URL whose origin is not in
     `allowed_origins` (comment-only lines are ignored);
   - a manifest with no capabilities.

Warnings do not change the exit code; load failures do.

## `kyx bundle <dir> [options]`

Build the zip that users install.

| Option                       | Default                | Meaning                                                              |
| ---------------------------- | ---------------------- | -------------------------------------------------------------------- |
| `-o, --output <file-or-dir>` | `./<id>-<version>.zip` | A path ending in `/` (or an existing folder) is treated as a folder. |
| `--no-check`                 | off                    | Skip the pre-bundle load and lint.                                   |

What happens:

1. Runs the same load check as `check` (refuses to bundle a broken extension).
2. Writes `manifest.json` first, then every `.js`/`.mjs` file in name order.
   Everything else (`types/`, `jsconfig.json`, READMEs, hidden files,
   `node_modules`) is **left out**.
3. Uses a fixed timestamp, so identical sources give a **byte-identical** zip.
4. Reopens the written zip exactly as the app would and loads it. If that
   fails the file is deleted and the command errors.

Prints the file list and size. The zip must stay under 16 MiB.

---

## `kyx media resolve <url> [options]`

Resolve a media URL (an embed page or a direct stream) with the same resolver
registry the app uses, and show what the player would receive. See
[Media source resolution](media-resolution.md).

| Option | Meaning |
| ------ | ------- |
| `-H, --header "Name: value"` | Request header sent while resolving (repeatable). |
| `--referer <url>` | Shortcut for `--header "Referer: <url>"`. |
| `--json` | Print `provider`, `status`, `format`, `url`, `headers` and `resolution_ms` as JSON. |

```text
$ kyx media resolve https://odvidhide.com/embed/abc --referer https://site.test/ep

Media Resolver

Provider: Vidhide
Status:   Resolved

Format:   HLS
URL:      https://cdn.example/video.m3u8

Headers:
  Origin:     https://odvidhide.com
  Referer:    https://odvidhide.com/embed/abc
  User-Agent: Mozilla/5.0 ...

Resolution time: 1.24s
```

Exit code is `0` when resolved and `1` when resolution failed (`Status:   Failed`
and an `Error:` line are printed instead). Direct `.m3u8`/`.mpd`/`.mp4`/`.webm`
URLs resolve immediately with the headers you passed. This command makes real
network requests.

## Typical workflow

```sh
kyx init mysite && cd mysite
# edit manifest.json (allowed_origins) and index.js
kyx run . -c ongoing --watch      # develop one capability at a time
kyx run . -q test                 # whole flow
kyx check .
# bump "version" in manifest.json
kyx bundle . -o ../dist/
```

## CI example

```yaml
- run: cargo kyx check extensions/mysite
- run: cargo kyx bundle extensions/mysite -o dist/
- uses: actions/upload-artifact@v4
  with: { name: extensions, path: dist/*.zip }
```

`kyx run` talks to real websites. Use it for local runtime testing; keep live-site runs out of CI unless you intentionally want site-availability checks. The repository's Node.js tooling remains responsible for source-level checks and package builds.
