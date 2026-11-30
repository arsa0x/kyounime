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

| Field             | Required | Rules                                                                                                           |
| ----------------- | -------- | --------------------------------------------------------------------------------------------------------------- |
| `id`              | yes      | 1–64 characters of `a-z 0-9 . _ -`, starting with a letter or digit, not ending in `.`. Unique and stable: it is the install folder name and the update key. |
| `name`            | yes      | 1–100 characters, shown to users.                                                                               |
| `version`         | yes      | 1–32 characters. Free text, shown to users; the app does not compare versions, so always change it when you release. |
| `api_version`     | yes      | Must be `1`.                                                                                                    |
| `content_types`   | yes      | Non-empty list containing `"anime"`, `"manga"`, or both.                                                       |
| `entry`           | no       | Main script, default `index.js`. Relative path, no `..`, must end in `.js` or `.mjs`.                           |
| `capabilities`    | yes      | Non-empty list from the table below. Each one must be exported by the script.                                   |
| `allowed_origins` | no       | Up to 16 `scheme://host[:port]` URLs (http or https) the script may contact. Default: none, i.e. no network.    |
| `image_headers`   | no       | Image request headers grouped by exact host or `*.domain` subdomain wildcard. Default: no custom headers. |

## Capabilities

| Capability | Function  | Input                              | Returns                |
| ---------- | --------- | ---------------------------------- | ---------------------- |
| `ongoing`  | `ongoing` | `{ page }`                         | `Page<ContentSummary>`   |
| `trending` | `trending`| `{ page }`                         | `Page<ContentSummary>`   |
| `search`   | `search`  | `{ query, page }`                  | `Page<ContentSummary>`   |
| `details`  | `details` | `{ id }`                           | `ContentDetails`, including its `episodes` (chapters for manga) |
| `media`    | `media`   | `{ content_id, episode_id }`         | `MediaSource[]` (page images for manga) |

The app hides UI for capabilities an extension does not declare, so declare
exactly what you implement. Full types: [API reference](api-reference.md).

## Origins

- Compared as `scheme://host[:port]`; default ports (80, 443) are dropped, so
  `https://example.com` and `https://example.com:443` are the same.
- Paths, credentials, queries and fragments are not allowed in the manifest.
- `https://example.com` does **not** allow `https://www.example.com` or
  `http://example.com`; list each one you use.
- Images and videos are loaded by the app, not by the extension, so cover
  and stream hosts do not need to be listed.

## Image headers

`image_headers` is optional and is separate from `allowed_origins`. It lets an
extension declare headers that the app should send when loading images from
specific hosts. For example, a CDN may require a `Referer` header even though
the extension itself does not download the image.

- `hosts` must contain at least one exact host (for example
  `img.example.com`) or subdomain wildcard (for example `*.example.com`).
- A wildcard matches subdomains only; it does not match the base domain.
- Header names and values are validated when the manifest is loaded. Connection
  and framing headers such as `Host` and `Content-Length` are rejected.
- When multiple rules match, later rules override earlier values.
- The rules are kept in the Rust manifest registry. `ExtensionInfo` does not
  expose the raw rules. Flutter calls `resolveImageHeaders(extensionId, imageUrl)`
  and receives only the headers matching that URL.
- Flutter performs the image request and decoding. Rust only validates the
  manifest rules and resolves the headers; image bytes do not pass through FRB.

The app applies these headers to extension-owned cover images. Headers returned
by an individual `MediaSource` remain per-item request metadata and should be
combined by the image-loading layer when loading chapter pages.

## Multiple files

The entry may import other files **by relative path** (`./util.js`,
`../lib/parse.mjs`; `.js`, `.mjs` and `/index.js` are tried automatically).
Bare imports (`import x from "lodash"`) do not work; bundle dependencies
into your own files first.
