# Media source resolution

## Responsibility

Anime extensions return MediaSource values. A source can be a direct playable
URL or a browser-oriented embed page. The player backend must receive a
playable media URL, not an embed page.

The Rust media subsystem owns provider selection and extraction. Flutter owns
player UI and playback state. QuickJS may be used by a provider implementation
when its extraction algorithm needs JavaScript; it is not a browser and does
not execute a full embed player.

## Current implementation

The subsystem currently provides:

- URL classification for direct HLS, DASH, MP4, and WebM URLs.
- Initial embed classification for Vidhide, MEGA, and ODCdn.
- A Vidhide HTTP resolver based on the existing Dart implementation: fetch
  embed HTML, inspect script configuration, unpack a classic Dean Edwards
  Packer payload when needed, and extract a stream URL.
- Source labels and extension headers are preserved. The extension Referer
  is used for the embed-page request; the embed URL becomes the playback
  Referer, with its origin and a browser User-Agent.

The resolver does not execute arbitrary page JavaScript or load a browser
engine. It currently recognizes hls4, hls3, hls2, and an HLS-valued file field.

## Limitations

- This is an initial port of the Dart extraction strategy, not a guarantee
  that every current Vidhide page variant is supported.
- Packer extraction handles the common single- or double-quoted payload form.
- No live provider request is performed by unit tests. Use sanitized captured
  HTML fixtures for deterministic regression tests.
- A resolved stream can still expire or require cookies/tokens not present in
  the page response. Playback must use the returned headers.
- MEGA and ODCdn are classified but do not have extractors yet.

## Design constraints

- Resolver implementations are shared by all anime extensions.
- A provider failure is isolated to that source; it must not discard other
  sources returned by the extension.
- Prefer HTTP-based extraction. Use QuickJS only for JavaScript-specific
  transformations or algorithms.
- Do not launch a browser engine as part of the default resolver path.
- Resolver HTTP requests validate URL schemes and preserve provider request
  context. Do not forward sensitive headers to unrelated origins.
- Signed URLs and tokens may expire; do not persist resolved URLs as durable
  source identifiers.
