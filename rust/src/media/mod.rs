//! Media-source classification and provider-specific resolution.
//!
//! Direct media URLs are handled by the registry. Embed pages are delegated to
//! provider implementations of [`MediaResolver`].

mod net;
mod resolver;
mod resolvers;
mod types;

pub use resolver::{MediaResolver, MediaResolverRegistry};
pub use types::{
    MediaFormat, MediaProvider, MediaReference, MediaResolveError, MediaSourceKind, ResolvedMedia,
    classify,
};

pub(crate) use types::parse_http_url;
