# Media source resolution

## Responsibility

Anime extensions return MediaSource values. A source can be a direct playable
URL or a browser-oriented embed page. The player backend must receive a
playable media URL, not an embed page.

The Rust media subsystem owns provider selection and extraction. Flutter owns
player UI and playback state. QuickJS may be used by a provider implementation
when its extraction algorithm needs JavaScript; it is not a browser and does
not execute a full embed player.

## Architecture

The media subsystem is organized around provider-specific implementations of
the MediaResolver trait:

- types.rs contains shared input, output, provider, format, and error types.
- resolver.rs defines MediaResolver and MediaResolverRegistry.
- resolvers/ contains one implementation per embed provider.
- mod.rs exposes the public media API.

A resolver reports its stable name, checks whether it supports a URL, and
resolves a MediaReference into ResolvedMedia. The registry stores heterogeneous
resolver implementations behind trait objects. The trait returns a boxed
future so it remains object-safe without requiring an additional async-trait
dependency.

Direct HLS, DASH, MP4, and WebM URLs bypass provider resolvers and are returned
with their source metadata intact. Embed URLs are delegated to the first
registered resolver whose supports method accepts the URL.

## Current implementation

The default registry currently registers Vidhide. Its resolver:

- Fetches the embed page using the source headers and a browser User-Agent.
- Inspects script configuration for hls4, hls3, hls2, or an HLS-valued file
  field.
- Unpacks the common Dean Edwards Packer payload form when needed.
- Resolves relative stream URLs against the final embed-page URL.
- Returns playback Referer, Origin, and User-Agent headers.

MEGA and ODCdn are currently recognized by URL classification only. They do
not have resolver implementations yet.

## Limitations

- Vidhide extraction is an initial port of the previous Dart strategy, not a
  guarantee that every current Vidhide page variant is supported.
- Packer extraction handles the common single- or double-quoted payload form.
- No live provider request is performed by unit tests. Use sanitized captured
  HTML fixtures for deterministic regression tests.
- A resolved stream can still expire or require cookies/tokens not present in
  the page response. Playback must use the returned headers.
- The resolver does not execute arbitrary page JavaScript or load a browser
  engine.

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
