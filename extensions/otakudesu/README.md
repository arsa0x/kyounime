# Otakudesu extension

A KyouNime Plugin API v1 extension ported from
[`packages/kyounime_scraper/lib/sources/otakudesu_source.dart`](https://github.com/arsa0x/kyounime/blob/main/packages/kyounime_scraper/lib/sources/otakudesu_source.dart).

## Capabilities

- Ongoing anime list with pagination
- Completed anime list with pagination
- Anime search
- Anime details, synopsis, genres and episodes
- Mirror/server discovery for episodes
- Otakudesu AJAX nonce flow to resolve an embed URL

## Package and install

The plugin archive must contain `manifest.json` and `index.js` at its root.
From the repository root, create an installable ZIP with:

```sh
cd extensions/otakudesu
zip -9 otakudesu.zip manifest.json index.js
```

Then open KyouNime's Plugin Manager, choose **Install from ZIP**, and select
`otakudesu.zip`.

## Notes

- The configured origin is `https://otakudesu.blog`, matching the existing
  scraper's test configuration. If the site changes domains, update
  `BASE` in `index.js` and rebuild the ZIP.
- Stream resolution returns the resolved iframe/embed URL. Actual playback
  depends on the player supporting that URL and any server-side restrictions.
- The site may change its HTML or AJAX actions at any time; this extension
  follows the current selectors and request flow in the Dart scraper.
