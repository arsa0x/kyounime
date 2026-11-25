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
  "capabilities": ["ongoing", "search", "details", "episodes", "media"],
  "allowed_origins": ["https://otakudesu.blog"]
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

## Capabilities

| Capability | Function  | Input                              | Returns                |
| ---------- | --------- | ---------------------------------- | ---------------------- |
| `ongoing`  | `ongoing` | `{ page }`                         | `Page<ContentSummary>`   |
| `trending` | `trending`| `{ page }`                         | `Page<ContentSummary>`   |
| `search`   | `search`  | `{ query, page }`                  | `Page<ContentSummary>`   |
| `details`  | `details` | `{ id }`                           | `ContentDetails`         |
| `episodes` | `episodes`| `{ id }`                           | `Episode[]` (chapters for manga) |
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

## Multiple files

The entry may import other files **by relative path** (`./util.js`,
`../lib/parse.mjs`; `.js`, `.mjs` and `/index.js` are tried automatically).
Bare imports (`import x from "lodash"`) do not work; bundle dependencies
into your own files first.
