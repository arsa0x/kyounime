# Getting started

This walks through creating, running and packaging an extension with the CLI.
(`cargo kyx …` is the same as `kyx …`; see the [CLI reference](../cli.md).)

## 1. Create it

```sh
kyx init otakudesu --content-type anime
cd otakudesu
```

You get:

```
otakudesu/
├── manifest.json        what the extension is and may do
├── index.js             your code
├── jsconfig.json        makes editors type-check index.js
└── types/               type definitions (editor only, never shipped)
```

The generated `index.js` returns sample data, so this already works:

```sh
kyx run . --query one
```

## 2. Allow the website

Extensions have **no network access** until the manifest lists the origins they
may call. Edit `manifest.json`:

```json
"allowed_origins": ["https://example.com"]
```

An origin is `scheme://host[:port]`, with no path.

## 3. Scrape a listing

Replace `ongoing` in `index.js`:

```js
const http = new Http("https://example.com");

export default {
  async ongoing({ page }) {
    const response = await http.get(page <= 1 ? "/new/" : `/new/page/${page}/`);
    if (!response.ok) throw new Error(`HTTP ${response.statusCode}`);

    const doc = new Document(response.text);

    const items = doc.select("article.item").map((el) => ({
      id: el.selectFirst("a")?.attr("href") ?? "",
      title: el.selectFirst("h2")?.normalizedText ?? "",
      poster: el.selectFirst("img")?.attr("src"),
      banner: el.selectFirst(".banner img")?.attr("src"),
    }));

    return { items, has_next: doc.selectFirst("a.next") !== undefined };
  },
  // trending, search, details (with its episodes), media ...
};
```

If you only implement some capabilities, **remove the others from
`capabilities` in the manifest**. Declaring one you do not export is an error.

## 4. Iterate quickly

```sh
kyx run . -c ongoing --watch      # re-runs on every save
kyx run . -c ongoing --json       # exactly what the app receives
kyx check .                       # manifest, exports, common mistakes
```

`run` without `-c` runs every declared capability in order and chains them:
`details` and `media` use the first result of the earlier steps (the first listing item, then the first episode of its `details`),
so one command exercises the whole flow. Pass `--id` / `--episode` to pick
specific ones.

## 5. Package and install

```sh
kyx bundle .          # -> otakudesu-0.1.0.zip
```

The zip contains only `manifest.json` and the scripts; `types/` and
`jsconfig.json` are left out. The CLI reopens the zip and loads it before
reporting success. Install it in the app from a file or a link.

To publish an update, **increase `version`** and bundle again. Installing a
zip with an existing id replaces it, and a broken update leaves the old
version working.

## Things that commonly go wrong

| Symptom                                           | Cause and fix                                                                                       |
| ------------------------------------------------- | --------------------------------------------------------------------------------------------------- |
| `Origin '…' is not listed in … allowed_origins`   | Add the origin to the manifest. A top-level `new Http(...)` fails the whole load.                  |
| `HTTP 301/302` and an empty page                  | Redirects are **not followed**. Read `response.headers["location"]` and request it yourself, or request the final URL. |
| `declared in the manifest but not exported`       | Remove the capability from the manifest, or implement it.                                           |
| `invalid result: missing field 'title'`           | Every item needs `id` and `title`; check selectors that returned `undefined`.                       |
| A selector returns nothing                         | The site changed, or the page is rendered by JavaScript (not supported: you get raw HTML only).     |
| `console.log` is not defined                      | There is no `console`. Throw an `Error` containing the data, or use `--json`.                       |
| `fetch`, `setTimeout`, `require` not defined      | Not available. Use `Http`. `kyx check` warns about them.                                       |
