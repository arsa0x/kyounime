# Media source resolution

## Responsibility

Anime extensions return MediaSource values. A source can be a direct playable
URL or a browser-oriented embed page. The player backend must receive a
playable media URL, not an embed page.

The Rust media subsystem owns routing and validation. Knowing how to read a
provider's embed page belongs to the **extension that returned it**, through its
`resolve` capability, so a changed player page is fixed by updating that
extension, not by releasing the app. Built-in resolvers remain only as a
fallback until extensions replace them. Flutter owns player UI and playback
state. Extensions run in QuickJS; it is not a browser and does not execute a
full embed player.

## Architecture

The media subsystem is organized around provider-specific implementations of
the MediaResolver trait:

- types.rs contains shared input, output, format, and error types.
- resolver.rs defines MediaResolver and MediaResolverRegistry.
- resolvers/ contains one implementation per embed provider.
- mod.rs exposes the public media API.

A resolver reports its stable name, checks whether it supports a URL, and
resolves a MediaReference into ResolvedMedia. The registry stores heterogeneous
resolver implementations behind trait objects. The trait returns a boxed
future so it remains object-safe without requiring an additional async-trait
dependency.

## Resolving through the extension

`resolve_media(extension_id, source)` handles an embed page like this:

1. Direct URLs return at once. The extension is not called.
2. The extension's `resolve` is called with the source as `media` returned it.
   Without that capability, or when it returns `null`, step 3 follows.
3. A built-in resolver that claims the page is tried, with the headers reduced
   to the allow-list in [Request rules](#request-rules).
4. If nothing resolved the page: `UnsupportedMedia`, or `MediaResolve` with
   what the extension reported.

The extension is only consulted once `init_extensions` has run. Calls to one
extension are queued and share the usual per-call timeout, so resolve the
server the user picked, not all of them at once.

Direct HLS, DASH, MP4, and WebM URLs bypass provider resolvers and are returned
with their source metadata intact. A URL is direct when its file extension says
so, or when the extension set `format` on the MediaSource (needed for streams
such as an HLS playlist served as `master.txt`); the hint wins over the file
extension. Embed URLs are delegated to the first registered resolver whose
supports method accepts the URL.

## Current implementation

The default registry currently registers Vidhide. Its resolver:

- Fetches the embed page using the allow-listed source headers (see
  [Request rules](#request-rules)) and a browser User-Agent.
- Inspects script configuration for hls4, hls3, hls2, or an HLS-valued file
  field.
- Unpacks the common Dean Edwards Packer payload form when needed.
- Resolves relative stream URLs against the final embed-page URL.
- Returns playback Referer, Origin, and User-Agent headers.

The app has no list of embed hosts of its own: which provider owns a page is
decided only by the resolvers' `supports` methods. MEGA and ODCdn pages
therefore have no resolver and fail with an `UnsupportedMedia` error.

## Request rules

These apply to every built-in resolver and live in `src/media/net.rs`.

- Only `referer`, `origin`, `user-agent`, and `accept-language` from the source
  headers reach a resolver. `cookie`, `authorization`, and any other header are
  dropped because they belong to the source site, not the embed provider.
  Direct media URLs are not affected: their headers go to the player intact.
- Redirects are followed at most 5 times, and only to https URLs with a real
  domain name. Plain http, IP literals, `localhost`, and `*.local` targets are
  refused. A public name that resolves to a private address is not detected.
- An embed page larger than 2 MiB is refused. The limit applies to the decoded
  body.
- A request has a 10 second connect timeout and a 20 second total timeout.
- If the HTTP client cannot be built, embed resolution fails with an
  `HTTP client unavailable` error instead of using an unconfigured client.
  Direct media still works.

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

- Built-in resolver implementations are shared by all anime extensions.
- A provider failure is isolated to that source; it must not discard other
  sources returned by the extension.
- Prefer HTTP-based extraction. Use QuickJS only for JavaScript-specific
  transformations or algorithms.
- Do not launch a browser engine as part of the default resolver path.
- Resolver HTTP requests validate URL schemes and preserve provider request
  context. The registry already limits the headers a resolver receives; new
  resolvers must not add sensitive headers of their own to requests.
- Signed URLs and tokens may expire; do not persist resolved URLs as durable
  source identifiers.
