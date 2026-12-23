//! Turn a `MediaSource` from an extension into something the player can open.
//!
//! Extensions return either a direct stream or an embed page. Direct HLS,
//! DASH, MP4 and WebM URLs (recognized by file extension, or by the `format`
//! the extension sets) come back unchanged. Embed pages go to the resolver
//! packages installed as extensions first, then to the built-in resolvers.
//! See `docs/media-resolution.md`.

use super::types::*;
use crate::media::ExtensionResolvers;
use crate::utils::state;

/// Resolve `source` into a playable stream.
///
/// Call it when the user picks a source, right before playback, and pass the
/// returned `headers` to the player: the URL is often signed and short lived.
/// Direct URLs and built-in resolvers work without `init_extensions`; resolver
/// packages are only consulted once it has run. Failures have kind
/// `UnsupportedMedia` (no resolver for this provider, or not an http(s) URL)
/// or `MediaResolve` (network error, no stream found in the page, or the
/// resolver packages failed). One failing source never affects the others:
/// resolve them independently.
pub async fn resolve_media(source: MediaSource) -> Result<ResolvedMedia, ExtensionError> {
    let reference = source.into();
    let packages = state::manager()
        .ok()
        .map(|manager| manager as &dyn ExtensionResolvers);

    Ok(state::media_resolvers()
        .resolve_with(&reference, packages)
        .await?
        .into())
}
