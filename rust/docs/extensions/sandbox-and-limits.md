# Sandbox and limits

Extensions are third-party code. They run in QuickJS with no access to the
file system, processes, environment or the rest of the app, and every
resource is bounded. This page lists the guarantees and the numbers.

## What an extension can do

- Run JavaScript (ES modules, async/await).
- Call `Http` against the origins in its manifest.
- Parse HTML with `Document`.
- Return data of the shapes in the [API reference](api-reference.md).

## What it cannot do

- Touch files, other extensions, the app's storage or the device.
- Contact a host that is not in `allowed_origins` (or, for a resolver package,
  an `https` host claimed in `resolve_hosts`). This is enforced in the core when
  `new Http()` is constructed, so it cannot be bypassed from script.
- Follow redirects automatically, use cookies or run a browser engine
  (JavaScript-rendered pages arrive as raw HTML).
- Schedule work (`setTimeout`), import packages or use `console`.

## Numbers

| Limit                                  | Value        |
| -------------------------------------- | ------------ |
| Time to load the script (top level)    | 5 s          |
| Time for one call                      | 30 s default (`call_timeout`); 15 s per source in "search all" |
| JavaScript heap per extension          | 64 MiB       |
| JavaScript stack                       | 256 KiB      |
| Returned JSON                          | 8 MiB        |
| HTTP request timeout                   | 15 s         |
| HTTP response body                     | 2 MiB        |
| HTML input / elements / depth          | 4 MiB / 200,000 / 256 |
| Allowed origins                        | 16           |
| Script files / size each               | 256 / 4 MiB  |
| Zip size / entries / unpacked total    | 16 MiB / 256 / 16 MiB |
| Manifest size                          | 64 KiB       |

A script that loops forever is interrupted at the deadline; one that exhausts
memory fails with a script error. Neither affects other extensions, because
each runs on its own thread with its own runtime.

## Installing untrusted zips

Before anything is written to the extensions folder the core checks that the
zip has no path escaping its folder (`../`), no absolute paths, no symlinks,
no duplicate entries and stays within the size limits. It then unpacks to a
staging folder, test-loads the extension, and only then swaps it in
atomically, keeping the previous version until the swap succeeds. A broken
update never replaces a working install.

The sandbox limits what a script can reach, not what it can *say*. A
malicious extension could still return misleading titles or links, so users
should install extensions only from sources they trust.
