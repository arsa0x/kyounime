# Kyounime documentation

Kyounime is an anime/manga app whose sources are **extensions**: small
JavaScript modules, shipped as zip files, that scrape a website. A Rust core
runs them in a sandbox and hands the results to the Flutter app.

| I want to…                                | Read                                                        |
| ----------------------------------------- | ----------------------------------------------------------- |
| Write my first extension                  | [Getting started](docs/extensions/getting-started.md)       |
| Know what `manifest.json` accepts         | [Manifest reference](docs/extensions/manifest.md)           |
| See every function, type and global       | [API reference](docs/extensions/api-reference.md)           |
| Know what an extension may and may not do | [Sandbox and limits](docs/extensions/sandbox-and-limits.md) |
| Use the `ky` command line tool            | [CLI reference](cli.md)                                     |
| Understand or integrate the Rust core     | [Core architecture](core.md)                                |

## The 30 second picture

```
extension.zip ──install──▶ <app dir>/extensions/<id>/{manifest.json, index.js}
                                   │
                  Dart ◀──frb──▶ Rust core ──▶ one QuickJS runtime per extension
                                                  │ globals: Http, Document
                                                  ▼
                                            the scraped website
```

- An extension declares **capabilities** (`ongoing`, `trending`, `search`,
  `details`, `episodes`, `media`) and implements one function for each.
- It can only reach websites listed in its manifest (`allowed_origins`).
- Everything it returns is validated by the core before the app sees it.
- The `kyounime` CLI runs the same code as the app, so what you see in the
  terminal is what the app gets.

## Conventions

- Field names in JavaScript are `snake_case` (`has_next`, `content_id`, `episode_id`),
  except the web-like properties of `Http`/`Document` (`statusCode`,
  `normalizedText`), which are `camelCase`.
- Page numbers start at 1.
- Type definitions live in `types/` (`kyounime.d.ts`, `extension.d.ts`, `api.d.ts`) ;
  `ky init` copies them into every new extension.
