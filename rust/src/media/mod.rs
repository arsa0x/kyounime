//! Media-source classification and resolution.
//!
//! Direct media URLs (recognized by file extension or by the format an
//! extension states) are handled here. Embed pages are read by the `resolve`
//! capability of the extension that returned them.

mod external;
mod resolver;
mod types;

pub use external::ExtensionResolver;
pub use resolver::resolve;
pub use types::{
    MediaFormat, MediaReference, MediaResolveError, MediaSourceKind, ResolvedMedia, classify,
};
