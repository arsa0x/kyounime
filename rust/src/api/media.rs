//! Turn a `MediaSource` from an extension into something the player can open.
//!
//! Extensions return either a direct stream or an embed page. Direct HLS,
//! DASH, MP4 and WebM URLs (recognized by file extension, or by the `format`
//! the extension sets) come back unchanged; embed pages of supported
//! providers are fetched and unpacked in Rust. See `docs/media-resolution.md`.

use super::types::*;
use crate::utils::state;

/// Resolve `source` into a playable stream.
///
/// Call it when the user picks a source, right before playback, and pass the
/// returned `headers` to the player: the URL is often signed and short lived.
/// Does not require `init_extensions`. Failures have kind `UnsupportedMedia`
/// (no resolver for this provider, or not an http(s) URL) or `MediaResolve`
/// (network error, or no stream found in the page). One failing source never
/// affects the others: resolve them independently.
pub async fn resolve_media(source: MediaSource) -> Result<ResolvedMedia, ExtensionError> {
    let reference = source.into();

    Ok(state::media_resolvers().resolve(&reference).await?.into())
}
