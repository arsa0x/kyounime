//! Turn a `MediaSource` from an extension into something the player can open.
//!
//! Extensions return either a direct stream or an embed page. Direct HLS,
//! DASH, MP4 and WebM URLs (recognized by file extension, or by the `format`
//! the extension sets) come back unchanged. Embed pages go to the `resolve`
//! of the extension that returned them, then to the built-in resolvers.
//! See `docs/media-resolution.md`.

use super::types::*;
use crate::media::ExtensionResolver;
use crate::utils::state;

/// Resolve `source`, returned by extension `extension_id`, into a playable
/// stream.
///
/// Call it when the user picks a source, right before playback, and pass the
/// returned `headers` to the player: the URL is often signed and short lived.
/// Direct URLs and built-in resolvers work without `init_extensions`; the
/// extension is only consulted once it has run. Failures have kind
/// `UnsupportedMedia` (nothing can resolve this page, or not an http(s) URL)
/// or `MediaResolve` (network error, no stream found in the page, or the
/// extension failed). One failing source never affects the others: resolve
/// them independently.
pub async fn resolve_media(
    extension_id: String,
    source: MediaSource,
) -> Result<ResolvedMedia, ExtensionError> {
    let reference = source.into();
    let owner = state::manager()
        .ok()
        .map(|manager| (manager as &dyn ExtensionResolver, extension_id.as_str()));

    Ok(state::media_resolvers()
        .resolve_with(&reference, owner)
        .await?
        .into())
}
