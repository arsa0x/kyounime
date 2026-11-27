# Media source resolution

## Responsibility

Anime extensions return `MediaSource` values. A source can be a direct
playable URL or a browser-oriented embed page. The player backend must receive
a playable media URL, not an embed page.

The Rust media subsystem owns the conversion:

```text
Extension MediaSource
        |
        v
MediaReference
        |
        v
Provider classification
        |
        +--> Direct media URL -------------------+
        |                                        |
        +--> Provider-specific resolver          |
                 |                               |
                 v                               |
             ResolvedMedia <---------------------+
                 |
                 v
             Flutter player
```

Flutter owns player UI and playback state. The Rust subsystem owns provider
selection, HTTP requests, cookies, request headers, and extraction. QuickJS
may be used by a provider implementation when its extraction algorithm needs
JavaScript; it is not a browser and does not execute a full embed player.

## Current implementation

The first slice adds pure URL classification and shared input/output types.
It recognizes direct HLS, DASH, MP4, and WebM URLs, plus the initial embed
families observed in KyouNime sources:

- Vidhide: `odvidhide.com`
- MEGA: `mega.nz`
- ODCdn: `desustream.net/dstream/odcdn/`

This classification does not fetch or resolve embed pages yet. Provider
extractors are added independently after their request flow and required
headers have been investigated. An unknown provider must not be treated as a
direct stream.

## Design constraints

- Resolver implementations are shared by all anime extensions.
- Preserve source labels and headers across resolution.
- A provider failure must be isolated to that source; it must not discard
  other sources returned by the extension.
- Prefer HTTP-based extraction. Use QuickJS only for JavaScript-specific
  transformations or algorithms.
- Do not launch a browser engine as part of the default resolver path.
- Keep resolver output format-neutral: HLS, DASH, MP4, WebM, and future
  supported formats are represented explicitly.
- Signed URLs and tokens may expire; do not persist resolved URLs as durable
  source identifiers.
- Resolver HTTP requests must validate URL schemes and avoid forwarding
  sensitive headers across unrelated origins.

## Next steps

1. Implement the resolver orchestration and direct-source pass-through.
2. Investigate and implement Vidhide extraction, with fixture-based tests.
3. Investigate ODCdn and MEGA separately; do not assume they share a protocol.
4. Expose the resolver through the Rust API and coordinate FRB generation
   before adding Dart callers.
5. Add player integration only after the Rust resolver returns a validated
   playable source.
