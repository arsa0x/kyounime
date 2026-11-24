# CLI reference

`kyounime` is the development tool for extension authors. It loads
extensions through the same code the app uses (runtime, limits, origin checks,
result validation), so a result here is what the app gets.

## Building it

The CLI is behind the `cli` cargo feature so app builds never compile it.

```sh
cd rust
cargo ky <command> …          # alias from rust/.cargo/config.toml
# which is shorthand for:
cargo run --features cli --bin ky -- <command> …

cargo install --path . --features cli --bin ky   # optional: install as `kyounime`
```

Exit codes: `0` everything passed, `1` something failed or the command could
not run. Errors go to stderr, results to stdout, so it works in scripts and CI.

`<path>` below means an extension **folder** or a **.zip**.

---

## `kyounime init <dir>`

Create a new extension from the templates in `rust/templates/`.

| Option                      | Default                 | Meaning                                                     |
| --------------------------- | ----------------------- | ----------------------------------------------------------- |
| `--id <id>`                 | folder name, lowercased | Manifest id (see [manifest rules](extensions/manifest.md)). |
| `--name <name>`             | the id                  | Display name.                                               |
| `--media-type anime\|manga` | `anime`                 |                                                             |

Creates `manifest.json`, `index.js` (sample data that passes `run`),
`jsconfig.json` and `types/*.d.ts` so editors type-check `index.js`. Refuses
to write into a non-empty folder.

To change what new extensions look like, edit the files in `templates/` and
rebuild; `{{id}}`, `{{name}}` and `{{media_types}}` are substituted.

## `kyounime run <path> [options]`

Run capabilities and print the results.

| Option                    | Default              | Meaning                                                                                           |
| ------------------------- | -------------------- | ------------------------------------------------------------------------------------------------- |
| `-c, --capability <name>` | all declared         | Run only this one; repeat for several. One of `ongoing trending search details episodes sources`. |
| `-q, --query <text>`      | –                    | Search text.                                                                                      |
| `-p, --page <n>`          | `1`                  | Page for listings.                                                                                |
| `--id <id>`               | first listing result | Title id for `details`, `episodes`, `sources`.                                                    |
| `--episode <id>`          | first episode        | Episode id for `sources`.                                                                         |
| `--timeout <secs>`        | `30`                 | Deadline per call.                                                                                |
| `--limit <n>`             | `5`                  | Items shown per result in the summary.                                                            |
| `--json`                  | off                  | Print the full validated result as JSON instead of a summary.                                     |
| `-w, --watch`             | off                  | Re-run when `manifest.json` or a script changes (folders only). Ctrl-C stops.                     |

How steps are chosen and chained:

- Steps run in a fixed order: ongoing, trending, search, details, episodes, sources.
- **Without `-c`**, every capability in the manifest runs. A step that lacks its
  input is _skipped_ (shown as `- search skipped: pass --query`) and does not
  fail the run.
- **With `-c`**, a requested step that cannot run (missing `--query`, no id)
  or is not declared in the manifest is a _failure_.
- `details`/`episodes` use `--id`, otherwise the first item of the first
  successful listing; `sources` also needs an episode (`--episode`, otherwise
  the first episode). The line `using '…' for the next steps` tells you what
  was picked.
- Results are validated like the app does, so a wrong shape shows as
  `invalid result: …`. Warnings (`⚠ no items`, `⚠ no cover`) mark data that is
  valid but suspicious.

Examples:

```sh
ky run .                                  # everything, no search
ky run . -q naruto                        # everything, with search
ky run . -c search -q naruto --json       # one capability, full output
ky run . -c sources --id abc --episode abc-12
ky run dist/site-1.0.0.zip -c ongoing     # test the exact zip you ship
ky run . -c ongoing --watch               # edit, save, see the result
```

## `ky check <path>`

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

## `ky bundle <dir> [options]`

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

## Typical workflow

```sh
ky init mysite && cd mysite
# edit manifest.json (allowed_origins) and index.js
ky run . -c ongoing --watch      # develop one capability at a time
ky run . -q test                 # whole flow
ky check .
# bump "version" in manifest.json
ky bundle . -o ../dist/
```

## CI example

```yaml
- run: cargo ky check extensions/mysite
- run: cargo ky bundle extensions/mysite -o dist/
- uses: actions/upload-artifact@v4
  with: { name: extensions, path: dist/*.zip }
```

Note that `run` talks to the real website, so keep it out of CI unless you
want site-availability checks.
