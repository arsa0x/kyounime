# Manifest reference

Every extension has a `manifest.json` at its root. Unknown fields are
ignored. The file may be at most 64 KiB.

```json
{
  "id": "otakudesu",
  "name": "Otakudesu",
  "version": "1.0.0",
  "api_version": 1,
  "content_types": ["anime"],
  "entry": "index.js",
  "capabilities": ["ongoing", "search", "details", "media"],
  "allowed_origins": ["https://otakudesu.blog"],
  "image_headers": [
    {
      "hosts": ["*.otakudesu.blog"],
      "headers": { "Referer": "https://otakudesu.blog/" }
    }
  ]
}
```

| Field             | Required | Rules                                                                                                                                                        |
| ----------------- | -------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `id`              | yes      | 1–64 characters of `a-z 0-9 . _ -`, starting with a letter or digit, not ending in `.`. Unique and stable: it is the install folder name and the update key. |
| `name`            | yes      | 1–100 characters, shown to users.                                                                                                                            |
| `version`         | yes      | 1–32 characters. Free text, shown to users; the app does not compare versions, so always change it when you release.                                         |
| `api_version`     | yes      | Must be `1`.                                                                                                                                                 |
| `content_types`   | yes      | Non-empty list containing `"anime"`, `"manga"`, or both.                                                                                                     |
| `entry`           | no       | Main script, default `index.js`. Relative path, no `..`, must end in `.js` or `.mjs`.                                                                        |
| `capabilities`    | yes      | Non-empty list from the table below. Each one must be exported by the script.                                                                                |
| `allowed_origins` | no       | Up to 16 `scheme://host[:port]` URLs (http or https) the script may contact, or `https://*.domain` wildcards. Default: none, i.e. no network. |
| `image_headers`   | no       | Image request headers grouped by exact host or `*.domain` subdomain wildcard. Default: no custom headers.                                                    |

## Capabilities

| Capability | Function   | Input                        | Returns                                                         |
| ---------- | ---------- | ---------------------------- | --------------------------------------------------------------- |
| `ongoing`  | `ongoing`  | `{ page }`                   | `Page<ContentSummary>`                                          |
| `complete` | `complete` | `{ page }`                   | `Page<ContentSummary>`                                          |
| `trending` | `trending` | `{ page }`                   | `Page<ContentSummary>`                                          |
| `upcoming` | `upcoming` | `{ page }`                   | `Page<ContentSummary>`                                          |
| `search`   | `search`   | `{ query, page }`            | `Page<ContentSummary>`                                          |
| `genres`   | `genres`   | `{ content_kind }`            | `Genre[]` (source-defined id and display name)                  |
| `genre_search` | `genre_search` | `{ genre_id, content_kind, page }` | `Page<ContentSummary>`                                          |
| `details`  | `details`  | `{ id }`                     | `ContentDetails`, including its `episodes` (chapters for manga) |
| `media`    | `media`    | `{ content_id, episode_id }` | `MediaSource[]` (page images for manga)                         |
| `resolve`  | `resolve`  | `MediaSource` (`{ url, label?, headers }`) | `MediaSource` (the stream), or `null` to decline         |

The app hides UI for capabilities an extension does not declare, so declare
exactly what you implement. Genre support is optional: a source may omit both
`genres` and `genre_search`; the app should offer genre browsing only when
both are declared. These capabilities are independent from keyword `search`.
Full types: [API reference](api-reference.md).

## Resolving embed pages

`media()` may return an embed page (a provider's player page) instead of a
stream. An extension that can read such pages also declares `resolve`, which
requires `media`:

```json
{
  "capabilities": ["search", "details", "media", "resolve"],
  "allowed_origins": ["https://otakudesu.blog", "https://*.odvidhide.com", "https://odvidhide.com"]
}
```

- When the user picks a source, the app calls `resolve` of the extension that
  returned it. No other extension is asked.
- `resolve` receives the source as `media()` returned it and returns the stream
  as a `MediaSource` (set `format` when the URL does not say what it is), or
  `null` when the page is not one it understands. Throw to report a failure.
- The result is validated: an http(s) URL, at most 16 headers, and none of the
  connection-level headers (`host`, `content-length`, ...).
- Keep the work in `resolve` rather than `media()`: only the picked server is
  resolved, so episodes load faster and signed URLs do not expire unused.

## Origins

- `https://*.example.com` allows every subdomain of `example.com` over https on
  the default port, but not `example.com` itself (list that separately). Use it
  for providers that rotate subdomains. `*.com` is rejected; public suffixes
  such as `co.id` cannot be detected, so claim only domains the provider owns.
- Compared as `scheme://host[:port]`; default ports (80, 443) are dropped, so
  `https://example.com` and `https://example.com:443` are the same.
- Paths, credentials, queries and fragments are not allowed in the manifest.
- `https://example.com` does **not** allow `https://www.example.com` or
  `http://example.com`; list each one you use.
- Posters, banners, chapter images and videos are loaded by the app,
  not by the extension, so their hosts do not need to be listed in
  `allowed_origins`. Use `image_headers` when an image host requires
  request headers.

## Image headers

`image_headers` is optional and separate from `allowed_origins`. It lets an
extension declare headers that the app should send when loading images from
specific hosts. For example, an image CDN may require a `Referer` header even
though the extension does not download the image itself.

- `hosts` must contain at least one exact host (for example
  `img.example.com`) or subdomain wildcard (for example `*.example.com`).
- A wildcard matches subdomains only; it does not match the base domain.
- Host patterns must be bare hosts: schemes, ports, paths and malformed
  wildcard patterns are rejected. Internationalized domain names must use
  punycode.
- Header names and values are validated when the manifest is loaded. Duplicate
  names (including names that differ only by case) and connection/framing
  headers such as `Host` and `Content-Length` are rejected.
- When multiple rules match, later rules override earlier values.
- The rules stay in the Rust manifest registry and are not copied into
  `ExtensionInfo`. Flutter calls the synchronous
  `resolveImageHeaders(extensionId, imageUrl)` API and receives only the
  manifest headers matching that URL.
- Rust validates the image URL and resolves the matching headers. Flutter
  performs the HTTP request, redirect handling, caching and image decoding;
  image bytes do not pass through FRB.

For chapter/page images, an individual `MediaSource` may also provide
per-image `headers`. The Flutter image-loading layer applies those headers as
overrides on top of the manifest headers. These per-image headers are retained
only while the request remains on the original origin; they are dropped after
a redirect to a different origin. Manifest rules are resolved again for each
redirect destination.

## Multiple files

The entry may import other files **by relative path** (`./util.js`,
`../lib/parse.mjs`; `.js`, `.mjs` and `/index.js` are tried automatically).
Bare imports (`import x from "lodash"`) do not work; bundle dependencies
into your own files first.
