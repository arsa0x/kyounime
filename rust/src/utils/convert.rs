//! Conversions between `kyounime_core` types and the Dart-facing ones.
//! Kept outside `api/` so flutter_rust_bridge does not try to expose them.

use std::fmt;

use crate::api::types::*;
use crate::extension::catalog::CatalogEntry;
use crate::extension::error::Error;
use crate::extension::manager::{BrokenExtension, InstallOutcome, SourceSearch};
use crate::extension::manifest::{Capability, ContentType, Manifest};
use crate::extension::models;

impl From<ContentKind> for ContentType {
    fn from(kind: ContentKind) -> Self {
        match kind {
            ContentKind::Anime => ContentType::Anime,
            ContentKind::Manga => ContentType::Manga,
        }
    }
}

impl From<ContentType> for ContentKind {
    fn from(content_type: ContentType) -> Self {
        match content_type {
            ContentType::Anime => ContentKind::Anime,
            ContentType::Manga => ContentKind::Manga,
        }
    }
}

impl From<CapabilityKind> for Capability {
    fn from(kind: CapabilityKind) -> Self {
        match kind {
            CapabilityKind::Ongoing => Capability::Ongoing,
            CapabilityKind::Complete => Capability::Complete,
            CapabilityKind::Trending => Capability::Trending,
            CapabilityKind::Upcoming => Capability::Upcoming,
            CapabilityKind::Search => Capability::Search,
            CapabilityKind::Genres => Capability::Genres,
            CapabilityKind::GenreSearch => Capability::GenreSearch,
            CapabilityKind::Details => Capability::Details,
            CapabilityKind::Media => Capability::Media,
            CapabilityKind::Resolve => Capability::Resolve,
        }
    }
}

impl From<Capability> for CapabilityKind {
    fn from(capability: Capability) -> Self {
        match capability {
            Capability::Ongoing => CapabilityKind::Ongoing,
            Capability::Complete => CapabilityKind::Complete,
            Capability::Trending => CapabilityKind::Trending,
            Capability::Upcoming => CapabilityKind::Upcoming,
            Capability::Search => CapabilityKind::Search,
            Capability::Genres => CapabilityKind::Genres,
            Capability::GenreSearch => CapabilityKind::GenreSearch,
            Capability::Details => CapabilityKind::Details,
            Capability::Media => CapabilityKind::Media,
            Capability::Resolve => CapabilityKind::Resolve,
        }
    }
}

impl From<Manifest> for ExtensionInfo {
    fn from(manifest: Manifest) -> Self {
        Self {
            id: manifest.id,
            name: manifest.name,
            version: manifest.version,
            content_kinds: manifest.content_types.into_iter().map(Into::into).collect(),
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

impl From<models::Genre> for Genre {
    fn from(genre: models::Genre) -> Self {
        Self {
            id: genre.id,
            name: genre.name,
        }
    }
}

impl From<models::ContentSummary> for ContentSummary {
    fn from(item: models::ContentSummary) -> Self {
        Self {
            id: item.id,
            title: item.title,
            poster: item.poster.or_else(|| item.cover.clone()),
            banner: item.banner,
            cover: item.cover,
            url: item.url,
        }
    }
}

impl From<models::Page<models::ContentSummary>> for ContentPage {
    fn from(page: models::Page<models::ContentSummary>) -> Self {
        Self {
            items: page.items.into_iter().map(Into::into).collect(),
            has_next: page.has_next,
        }
    }
}

impl From<models::ContentDetails> for ContentDetails {
    fn from(details: models::ContentDetails) -> Self {
        Self {
            id: details.id,
            title: details.title,
            poster: details.poster.or_else(|| details.cover.clone()),
            banner: details.banner,
            cover: details.cover,
            description: details.description,
            status: details.status,
            genres: details.genres,
            url: details.url,
            episodes: details.episodes.into_iter().map(Into::into).collect(),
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
            format: source
                .format
                .map(|format| MediaFormat::from(crate::media::MediaFormat::from(format))),
        }
    }
}

impl From<MediaSource> for crate::media::MediaReference {
    fn from(source: MediaSource) -> Self {
        Self {
            url: source.url,
            label: source.label,
            headers: source.headers.into_iter().collect(),
            format: source.format.map(crate::media::MediaFormat::from),
        }
    }
}

impl From<MediaFormat> for crate::media::MediaFormat {
    fn from(format: MediaFormat) -> Self {
        match format {
            MediaFormat::Hls => Self::Hls,
            MediaFormat::Dash => Self::Dash,
            MediaFormat::Mp4 => Self::Mp4,
            MediaFormat::Webm => Self::Webm,
            MediaFormat::Unknown => Self::Unknown,
        }
    }
}

impl From<crate::media::MediaFormat> for MediaFormat {
    fn from(format: crate::media::MediaFormat) -> Self {
        use crate::media::MediaFormat as Core;

        match format {
            Core::Hls => Self::Hls,
            Core::Dash => Self::Dash,
            Core::Mp4 => Self::Mp4,
            Core::Webm => Self::Webm,
            Core::Unknown => Self::Unknown,
        }
    }
}

impl From<crate::media::ResolvedMedia> for ResolvedMedia {
    fn from(media: crate::media::ResolvedMedia) -> Self {
        Self {
            url: media.url,
            label: media.label,
            headers: media.headers.into_iter().collect(),
            format: media.format.into(),
        }
    }
}

impl From<crate::media::MediaResolveError> for ExtensionError {
    fn from(error: crate::media::MediaResolveError) -> Self {
        use crate::media::MediaResolveError as Core;

        let kind = match error {
            Core::InvalidUrl(_) | Core::UnsupportedProvider(_) => ErrorKind::UnsupportedMedia,
            Core::Request(_) | Core::StreamNotFound => ErrorKind::MediaResolve,
        };

        Self {
            kind,
            message: error.to_string(),
            extension_id: None,
        }
    }
}

impl CatalogExtension {
    pub(crate) fn new(entry: CatalogEntry, installed_version: Option<String>) -> Self {
        Self {
            update_available: installed_version
                .as_deref()
                .is_some_and(|installed| entry.is_update_for(installed)),
            compatible: entry.is_compatible(),
            installed_version,
            id: entry.id,
            name: entry.name,
            version: entry.version,
            description: entry.description,
            content_kinds: entry.content_types.into_iter().map(Into::into).collect(),
            capabilities: entry.capabilities.into_iter().map(Into::into).collect(),
            icon: entry.icon,
            homepage: entry.homepage,
            maintainers: entry.maintainers,
        }
    }
}

impl From<Error> for ExtensionError {
    fn from(error: Error) -> Self {
        let message = error.to_string();

        let (kind, extension_id) = match error {
            Error::NotFound(id) => (ErrorKind::NotFound, Some(id)),
            Error::Disabled(id) => (ErrorKind::Disabled, Some(id)),
            Error::Unsupported { id, .. } => (ErrorKind::Unsupported, Some(id)),
            Error::Package(_) => (ErrorKind::InvalidPackage, None),
            Error::Manifest(_) => (ErrorKind::InvalidManifest, None),
            Error::Io(_) => (ErrorKind::Io, None),
            Error::MissingExport(_) => (ErrorKind::MissingExport, None),
            Error::Script(_) => (ErrorKind::Script, None),
            Error::Timeout => (ErrorKind::Timeout, None),
            Error::InvalidResult(_) => (ErrorKind::InvalidResult, None),
            Error::WorkerStopped => (ErrorKind::WorkerStopped, None),
            Error::Network(_) => (ErrorKind::Network, None),
            Error::Catalog(_) => (ErrorKind::InvalidCatalog, None),
            Error::ChecksumMismatch => (ErrorKind::ChecksumMismatch, None),
            Error::Incompatible { id, .. } => (ErrorKind::Incompatible, Some(id)),
            Error::Job(_) => (ErrorKind::Script, None),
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

#[cfg(test)]
mod tests {
    use super::*;
    use std::collections::{BTreeMap, HashMap};

    #[test]
    fn content_and_capability_enums_round_trip() {
        for (kind, content_type) in [
            (ContentKind::Anime, ContentType::Anime),
            (ContentKind::Manga, ContentType::Manga),
        ] {
            assert_eq!(ContentType::from(kind), content_type);
            assert_eq!(ContentKind::from(content_type), kind);
        }

        for (kind, capability) in [
            (CapabilityKind::Ongoing, Capability::Ongoing),
            (CapabilityKind::Complete, Capability::Complete),
            (CapabilityKind::Trending, Capability::Trending),
            (CapabilityKind::Upcoming, Capability::Upcoming),
            (CapabilityKind::Search, Capability::Search),
            (CapabilityKind::Details, Capability::Details),
            (CapabilityKind::Media, Capability::Media),
            (CapabilityKind::Resolve, Capability::Resolve),
        ] {
            assert_eq!(Capability::from(kind), capability);
            assert_eq!(CapabilityKind::from(capability), kind);
        }
    }

    #[test]
    fn extension_models_convert_to_dart_models_without_losing_fields() {
        let summary = models::ContentSummary {
            id: "42".into(),
            title: "Example".into(),
            poster: None,
            banner: Some("banner.jpg".into()),
            cover: Some("cover.jpg".into()),
            url: Some("https://example.com/title".into()),
        };
        let page = models::Page {
            items: vec![summary],
            has_next: true,
        };
        let dart_page = ContentPage::from(page);
        assert_eq!(dart_page.items[0].id, "42");
        assert_eq!(dart_page.items[0].cover.as_deref(), Some("cover.jpg"));
        assert_eq!(dart_page.items[0].poster.as_deref(), Some("cover.jpg"));
        assert_eq!(dart_page.items[0].banner.as_deref(), Some("banner.jpg"));
        assert!(dart_page.has_next);

        let details = ContentDetails::from(models::ContentDetails {
            id: "42".into(),
            title: "Example".into(),
            poster: Some("poster.jpg".into()),
            banner: None,
            cover: None,
            description: Some("Description".into()),
            status: Some("Ongoing".into()),
            genres: vec!["Action".into()],
            url: None,
            episodes: vec![models::Episode {
                id: "e1".into(),
                title: Some("One".into()),
                number: Some(1.0),
                date: None,
            }],
        });
        assert_eq!(details.poster.as_deref(), Some("poster.jpg"));
        assert_eq!(details.banner, None);
        assert_eq!(details.description.as_deref(), Some("Description"));

        let legacy_details = ContentDetails::from(models::ContentDetails {
            id: "legacy".into(),
            title: "Legacy".into(),
            poster: None,
            banner: None,
            cover: Some("legacy-cover.jpg".into()),
            description: None,
            status: None,
            genres: Vec::new(),
            url: None,
            episodes: Vec::new(),
        });
        assert_eq!(legacy_details.poster.as_deref(), Some("legacy-cover.jpg"));
        assert_eq!(legacy_details.cover.as_deref(), Some("legacy-cover.jpg"));
        assert_eq!(details.genres, ["Action"]);
        assert_eq!(details.episodes.len(), 1);
        assert_eq!(details.episodes[0].id, "e1");
        assert_eq!(details.episodes[0].number, Some(1.0));

        let episode = Episode::from(models::Episode {
            id: "chapter-10".into(),
            title: Some("Chapter 10".into()),
            number: Some(10.5),
            date: None,
        });
        assert_eq!(episode.id, "chapter-10");
        assert_eq!(episode.number, Some(10.5));

        let media = MediaSource::from(models::MediaSource {
            url: "https://cdn.example/page.jpg".into(),
            label: Some("Page 1".into()),
            headers: BTreeMap::from([("referer".into(), "https://example.com".into())]),
            format: None,
        });
        assert_eq!(media.label.as_deref(), Some("Page 1"));
        assert_eq!(media.format, None);

        let stream = MediaSource::from(models::MediaSource {
            url: "https://cdn.example/hls/abc/master.txt".into(),
            label: None,
            headers: BTreeMap::new(),
            format: Some(models::StreamFormat::Hls),
        });
        assert_eq!(stream.format, Some(MediaFormat::Hls));

        let reference = crate::media::MediaReference::from(stream);
        assert_eq!(reference.format, Some(crate::media::MediaFormat::Hls));
        assert_eq!(
            media.headers,
            HashMap::from([("referer".into(), "https://example.com".into())])
        );
    }

    #[test]
    fn core_errors_map_to_dart_error_kinds() {
        let cases = [
            (
                Error::NotFound("missing".into()),
                ErrorKind::NotFound,
                Some("missing"),
            ),
            (
                Error::Unsupported {
                    id: "site".into(),
                    capability: Capability::Media,
                },
                ErrorKind::Unsupported,
                Some("site"),
            ),
            (
                Error::Package("bad zip".into()),
                ErrorKind::InvalidPackage,
                Some("site"),
            ),
            (
                Error::Manifest("bad manifest".into()),
                ErrorKind::InvalidManifest,
                Some("site"),
            ),
            (Error::Io("disk error".into()), ErrorKind::Io, Some("site")),
            (
                Error::MissingExport(Capability::Search),
                ErrorKind::MissingExport,
                Some("site"),
            ),
            (
                Error::Script("script failed".into()),
                ErrorKind::Script,
                Some("site"),
            ),
            (Error::Timeout, ErrorKind::Timeout, Some("site")),
            (
                Error::Network("offline".into()),
                ErrorKind::Network,
                Some("site"),
            ),
            (
                Error::Catalog("bad".into()),
                ErrorKind::InvalidCatalog,
                Some("site"),
            ),
            (
                Error::ChecksumMismatch,
                ErrorKind::ChecksumMismatch,
                Some("site"),
            ),
            (
                Error::InvalidResult("wrong shape".into()),
                ErrorKind::InvalidResult,
                Some("site"),
            ),
            (Error::WorkerStopped, ErrorKind::WorkerStopped, Some("site")),
        ];

        for (error, expected_kind, expected_extension_id) in cases {
            let dart_error = ExtensionError::from(error).for_extension("site");
            assert_eq!(dart_error.kind, expected_kind);
            assert_eq!(dart_error.extension_id.as_deref(), expected_extension_id);
            assert!(!dart_error.message.is_empty());
        }
    }

    #[test]
    fn known_extension_ids_are_not_overwritten_when_attaching_context() {
        let error =
            ExtensionError::from(Error::NotFound("missing".into())).for_extension("fallback");
        assert_eq!(error.extension_id.as_deref(), Some("missing"));
    }
}
