//! Conversions between `kyounime_core` types and the Dart-facing ones.
//! Kept outside `api/` so flutter_rust_bridge does not try to expose them.

use std::fmt;

use crate::api::types::*;
use crate::extension::error::Error;
use crate::extension::manager::{BrokenExtension, InstallOutcome, SourceSearch};
use crate::extension::manifest::{Capability, Manifest, MediaType};
use crate::extension::models;

impl From<MediaKind> for MediaType {
    fn from(kind: MediaKind) -> Self {
        match kind {
            MediaKind::Anime => MediaType::Anime,
            MediaKind::Manga => MediaType::Manga,
        }
    }
}

impl From<MediaType> for MediaKind {
    fn from(media_type: MediaType) -> Self {
        match media_type {
            MediaType::Anime => MediaKind::Anime,
            MediaType::Manga => MediaKind::Manga,
        }
    }
}

impl From<CapabilityKind> for Capability {
    fn from(kind: CapabilityKind) -> Self {
        match kind {
            CapabilityKind::Ongoing => Capability::Ongoing,
            CapabilityKind::Trending => Capability::Trending,
            CapabilityKind::Search => Capability::Search,
            CapabilityKind::Details => Capability::Details,
            CapabilityKind::Episodes => Capability::Episodes,
            CapabilityKind::Sources => Capability::Sources,
        }
    }
}

impl From<Capability> for CapabilityKind {
    fn from(capability: Capability) -> Self {
        match capability {
            Capability::Ongoing => CapabilityKind::Ongoing,
            Capability::Trending => CapabilityKind::Trending,
            Capability::Search => CapabilityKind::Search,
            Capability::Details => CapabilityKind::Details,
            Capability::Episodes => CapabilityKind::Episodes,
            Capability::Sources => CapabilityKind::Sources,
        }
    }
}

impl From<Manifest> for ExtensionInfo {
    fn from(manifest: Manifest) -> Self {
        Self {
            id: manifest.id,
            name: manifest.name,
            version: manifest.version,
            media_kind: manifest.media_type.into(),
            capabilities: manifest.capabilities.into_iter().map(Into::into).collect(),
            allowed_origins: manifest.allowed_origins,
        }
    }
}

impl From<BrokenExtension> for BrokenExtensionInfo {
    fn from(broken: BrokenExtension) -> Self {
        Self {
            folder: broken.folder,
            error: broken.error,
        }
    }
}

impl From<InstallOutcome> for InstallResult {
    fn from(outcome: InstallOutcome) -> Self {
        Self {
            extension: outcome.manifest.into(),
            previous_version: outcome.previous_version,
        }
    }
}

impl From<models::MediaSummary> for MediaSummary {
    fn from(item: models::MediaSummary) -> Self {
        Self {
            id: item.id,
            title: item.title,
            cover: item.cover,
            url: item.url,
        }
    }
}

impl From<models::Page<models::MediaSummary>> for MediaPage {
    fn from(page: models::Page<models::MediaSummary>) -> Self {
        Self {
            items: page.items.into_iter().map(Into::into).collect(),
            has_next: page.has_next,
        }
    }
}

impl From<models::MediaDetails> for MediaDetails {
    fn from(details: models::MediaDetails) -> Self {
        Self {
            id: details.id,
            title: details.title,
            cover: details.cover,
            description: details.description,
            status: details.status,
            genres: details.genres,
            url: details.url,
        }
    }
}

impl From<models::Episode> for Episode {
    fn from(episode: models::Episode) -> Self {
        Self {
            id: episode.id,
            title: episode.title,
            number: episode.number,
            date: episode.date,
        }
    }
}

impl From<models::MediaSource> for MediaSource {
    fn from(source: models::MediaSource) -> Self {
        Self {
            url: source.url,
            label: source.label,
            headers: source.headers.into_iter().collect(),
        }
    }
}

impl From<Error> for ExtensionError {
    fn from(error: Error) -> Self {
        let message = error.to_string();

        let (kind, extension_id) = match error {
            Error::NotFound(id) => (ErrorKind::NotFound, Some(id)),
            Error::Unsupported { id, .. } => (ErrorKind::Unsupported, Some(id)),
            Error::Package(_) => (ErrorKind::InvalidPackage, None),
            Error::Manifest(_) => (ErrorKind::InvalidManifest, None),
            Error::Io(_) => (ErrorKind::Io, None),
            Error::MissingExport(_) => (ErrorKind::MissingExport, None),
            Error::Script(_) => (ErrorKind::Script, None),
            Error::Timeout => (ErrorKind::Timeout, None),
            Error::InvalidResult(_) => (ErrorKind::InvalidResult, None),
            Error::WorkerStopped => (ErrorKind::WorkerStopped, None),
        };

        Self {
            kind,
            message,
            extension_id,
        }
    }
}

impl ExtensionError {
    pub(crate) fn not_initialized() -> Self {
        Self {
            kind: ErrorKind::NotInitialized,
            message: "init_extensions must be called before using extensions".into(),
            extension_id: None,
        }
    }

    /// Attach the extension a failure belongs to, unless already known.
    pub(crate) fn for_extension(mut self, id: &str) -> Self {
        self.extension_id.get_or_insert_with(|| id.to_owned());
        self
    }
}

impl fmt::Display for ExtensionError {
    fn fmt(&self, formatter: &mut fmt::Formatter<'_>) -> fmt::Result {
        formatter.write_str(&self.message)
    }
}

impl std::error::Error for ExtensionError {}

impl From<SourceSearch> for SourceSearchResult {
    fn from(answer: SourceSearch) -> Self {
        let id = answer.extension.id.clone();

        let (page, error) = match answer.result {
            Ok(page) => (Some(page.into()), None),
            Err(error) => (None, Some(ExtensionError::from(error).for_extension(&id))),
        };

        Self {
            extension_id: id,
            extension_name: answer.extension.name,
            page,
            error,
        }
    }
}
