//! Media-source classification and provider-specific resolution.
//!
//! Direct media URLs (recognized by file extension or by the format an
//! extension states) are handled by the registry. Embed pages are delegated to
//! provider implementations of [`MediaResolver`].

mod external;
mod net;
mod resolver;
mod resolvers;
mod types;

pub use external::ExtensionResolvers;
pub use resolver::{MediaResolver, MediaResolverRegistry};
pub use types::{
    MediaFormat, MediaReference, MediaResolveError, MediaSourceKind, ResolvedMedia, classify,
};

pub(crate) use types::parse_http_url;
