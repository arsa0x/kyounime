# Media source resolution

## Responsibility

Anime extensions return MediaSource values. A source can be a direct playable
URL or a browser-oriented embed page. The player backend must receive a
playable media URL, not an embed page.

The Rust media subsystem owns routing and validation only. Knowing how to read
a provider's embed page belongs to the **extension that returned it**, through
its `resolve` capability, so a changed player page is fixed by updating that
extension, not by releasing the app. The core has no resolver for any provider.
Flutter owns player UI and playback state. Extensions run in QuickJS; it is not
a browser and does not execute a full embed player.

## Architecture

- `types.rs` contains shared input, output, format, and error types.
- `resolver.rs` routes a source: direct media, or the owning extension.
- `external.rs` calls that extension and checks what it returns.
- `mod.rs` exposes the public media API.

## Resolving through the extension

`resolve_media(extension_id, source)` handles a source like this:

1. Direct URLs return at once, with their headers intact. The extension is not
   called.
2. Otherwise the extension's `resolve` is called with the source as `media`
   returned it.
3. The stream it returns is checked: an http(s) URL of at most 8 KiB, at most
   16 headers with values of at most 4 KiB, and no header that a player must
   not be handed (such as `host` or `content-length`).

The outcome is `UnsupportedMedia` when the URL is not http(s), or nothing can
read the page (no `resolve` capability, or it returned `null`), and
`MediaResolve` when the extension failed or returned something unsafe.

A URL is direct when its file extension says so (HLS, DASH, MP4, WebM), or
when the extension set `format` on the MediaSource (needed for streams such as
an HLS playlist served as `master.txt`); the hint wins over the file extension.

An embed page needs `init_extensions` to have run. Calls to one extension are
queued and share the usual per-call timeout, so resolve the server the user
picked, not all of them at once.

The requests a `resolve` makes follow the same rules as the rest of the
extension, including `allowed_origins`; see the
[extension documentation](extensions/README.md).

## Design constraints

- A provider failure is isolated to that source; it must not discard other
  sources returned by the extension.
- Signed URLs and tokens may expire; do not persist resolved URLs as durable
  source identifiers.
- A resolved stream can still require cookies or tokens that its headers do not
  carry. Playback must use the returned headers.

To try a `resolve` while writing an extension, run
`kyx run <dir> -c resolve --url <page>`; see the [CLI](cli.md).
