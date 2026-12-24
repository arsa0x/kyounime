//! The data extensions return, validated on the Rust side.
//!
//! Extension scripts are third-party code, so everything they return is
//! deserialized into these types and rejected if a required field is missing
//! or has the wrong type. Unknown extra fields are ignored. Field names are
//! `snake_case` in JavaScript, matching `types/extension.d.ts`.

use std::collections::BTreeMap;

use serde::{Deserialize, Deserializer, Serialize};

/// Ids are opaque strings, but scrapers often get them as numbers from JSON
/// APIs, so a number is accepted and converted.
fn id_from_string_or_number<'de, D: Deserializer<'de>>(
    deserializer: D,
) -> Result<String, D::Error> {
    #[derive(Deserialize)]
    #[serde(untagged)]
    enum Id {
        Text(String),
        Number(serde_json::Number),
    }

    match Id::deserialize(deserializer)? {
        Id::Text(text) => Ok(text),
        Id::Number(number) => Ok(number.to_string()),
    }
}

/// One page of a listing. Page numbers start at 1.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Page<T> {
    pub items: Vec<T>,
    #[serde(default)]
    pub has_next: bool,
}

/// A title in a listing (ongoing, trending, search results).
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct ContentSummary {
    #[serde(deserialize_with = "id_from_string_or_number")]
    pub id: String,
    pub title: String,
    /// Portrait artwork used for posters and listing cards.
    #[serde(default)]
    pub poster: Option<String>,
    /// Landscape artwork used for featured backgrounds.
    #[serde(default)]
    pub banner: Option<String>,
    /// Legacy image field. New extensions should use `poster`.
    #[serde(default)]
    pub cover: Option<String>,
    /// The page on the original website, if any.
    #[serde(default)]
    pub url: Option<String>,
}

/// A genre/category exposed by a source. The id is opaque and is passed
/// back to the source when requesting titles in that genre.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Genre {
    #[serde(deserialize_with = "id_from_string_or_number")]
    pub id: String,
    pub name: String,
}

/// A title with everything needed to open it, including its episodes
/// (anime) or chapters (manga), so the app needs one call, and one page
/// fetch on the website, to show a title.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct ContentDetails {
    #[serde(deserialize_with = "id_from_string_or_number")]
    pub id: String,
    pub title: String,
    /// Portrait artwork used for the details poster.
    #[serde(default)]
    pub poster: Option<String>,
    /// Landscape artwork used for the details backdrop.
    #[serde(default)]
    pub banner: Option<String>,
    /// Legacy image field. New extensions should use `poster`.
    #[serde(default)]
    pub cover: Option<String>,
    #[serde(default)]
    pub description: Option<String>,
    /// Free text such as "Ongoing" or "Completed"; sites do not agree on a
    /// vocabulary, so it is not an enum.
    #[serde(default)]
    pub status: Option<String>,
    #[serde(default)]
    pub genres: Vec<String>,
    #[serde(default)]
    pub url: Option<String>,
    /// Episodes (anime) or chapters (manga), in the order the app should show
    /// them. Empty for a title without any (yet).
    #[serde(default)]
    pub episodes: Vec<Episode>,
}

/// An anime episode or a manga chapter.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Episode {
    #[serde(deserialize_with = "id_from_string_or_number")]
    pub id: String,
    #[serde(default)]
    pub title: Option<String>,
    #[serde(default)]
    pub number: Option<f64>,
    /// As shown by the site; no date format is enforced.
    #[serde(default)]
    pub date: Option<String>,
}

/// The streaming protocol or container of a [`MediaSource`] that is already
/// playable, as an extension states it.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum StreamFormat {
    Hls,
    Dash,
    Mp4,
    Webm,
}

/// A playable stream (anime) or a page image (manga).
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct MediaSource {
    pub url: String,
    /// For example "720p" or "Server 2".
    #[serde(default)]
    pub label: Option<String>,
    /// Headers the player or image loader must send, such as `referer`.
    #[serde(default)]
    pub headers: BTreeMap<String, String>,
    /// Set it when `url` already is the stream but its file extension does not
    /// say so (an HLS playlist named `master.txt`, for example). The app then
    /// plays the URL as is instead of treating it as an embed page.
    #[serde(default)]
    pub format: Option<StreamFormat>,
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn accepts_numeric_ids_and_missing_optionals() {
        let page: Page<ContentSummary> = serde_json::from_str(
            r#"{"items":[{"id":42,"title":"A"},{"id":"b","title":"B","cover":"c","extra":1}]}"#,
        )
        .unwrap();

        assert_eq!(page.items[0].id, "42");
        assert_eq!(page.items[1].cover.as_deref(), Some("c"));
        assert_eq!(page.items[1].poster, None);
        assert_eq!(page.items[1].banner, None);
        assert!(!page.has_next);
    }

    #[test]
    fn genre_ids_accept_strings_and_numbers() {
        let genres: Vec<Genre> = serde_json::from_value(serde_json::json!([
            { "id": 12, "name": "Action" },
            { "id": "slice-of-life", "name": "Slice of Life" }
        ]))
        .unwrap();
        assert_eq!(genres[0].id, "12");
        assert_eq!(genres[0].name, "Action");
        assert_eq!(genres[1].id, "slice-of-life");
    }

    #[test]
    fn deserializes_all_extension_models_and_optional_fields() {
        let details: ContentDetails = serde_json::from_value(serde_json::json!({
            "id": 123,
            "title": "Example",
            "description": "Description",
            "status": "Ongoing",
            "genres": ["Action", "Adventure"],
            "episodes": [{ "id": 7, "number": 1 }, { "id": "8", "title": "Two" }],
            "unknown": true
        }))
        .unwrap();
        assert_eq!(details.episodes.len(), 2);
        assert_eq!(details.episodes[0].id, "7");
        assert_eq!(details.episodes[1].title.as_deref(), Some("Two"));
        assert_eq!(details.id, "123");
        assert_eq!(details.cover, None);
        assert_eq!(details.poster, None);
        assert_eq!(details.banner, None);
        assert_eq!(
            details.genres,
            vec!["Action".to_string(), "Adventure".to_string()]
        );
        assert_eq!(details.url, None);

        let bare: ContentDetails = serde_json::from_str(r#"{"id":"x","title":"x"}"#).unwrap();
        assert!(bare.episodes.is_empty(), "episodes default to none");
        assert_eq!(bare.poster, None);
        assert_eq!(bare.banner, None);
        assert_eq!(bare.cover, None);

        let images: ContentDetails = serde_json::from_value(serde_json::json!({
            "id": "images",
            "title": "Images",
            "poster": "poster.jpg",
            "banner": "banner.jpg",
            "cover": "legacy.jpg"
        }))
        .unwrap();
        assert_eq!(images.poster.as_deref(), Some("poster.jpg"));
        assert_eq!(images.banner.as_deref(), Some("banner.jpg"));
        assert_eq!(images.cover.as_deref(), Some("legacy.jpg"));

        let episode: Episode = serde_json::from_value(serde_json::json!({
            "id": "chapter-10",
            "number": 10.5
        }))
        .unwrap();
        assert_eq!(episode.number, Some(10.5));
        assert_eq!(episode.title, None);
        assert_eq!(episode.date, None);

        let media: MediaSource = serde_json::from_value(serde_json::json!({
            "url": "https://cdn.example/image.jpg",
            "headers": { "referer": "https://example.com" }
        }))
        .unwrap();
        assert_eq!(media.label, None);
        assert_eq!(
            media.headers.get("referer").map(String::as_str),
            Some("https://example.com")
        );
    }

    #[test]
    fn media_source_format_is_optional_and_strict() {
        let without: MediaSource =
            serde_json::from_str(r#"{"url":"https://cdn.example/v"}"#).unwrap();
        assert_eq!(without.format, None);

        for (text, expected) in [
            ("hls", StreamFormat::Hls),
            ("dash", StreamFormat::Dash),
            ("mp4", StreamFormat::Mp4),
            ("webm", StreamFormat::Webm),
        ] {
            let source: MediaSource = serde_json::from_str(&format!(
                r#"{{"url":"https://cdn.example/v","format":"{text}"}}"#
            ))
            .unwrap();
            assert_eq!(source.format, Some(expected));
        }

        for bad in [r#""m3u8""#, r#""HLS""#, r#""unknown""#, "1", "true"] {
            assert!(
                serde_json::from_str::<MediaSource>(&format!(
                    r#"{{"url":"https://cdn.example/v","format":{bad}}}"#
                ))
                .is_err(),
                "{bad}"
            );
        }
    }

    #[test]
    fn page_defaults_has_next_and_preserves_explicit_value() {
        let first: Page<ContentSummary> =
            serde_json::from_str(r#"{"items":[{"id":"one","title":"One"}]}"#).unwrap();
        assert!(!first.has_next);

        let second: Page<ContentSummary> =
            serde_json::from_str(r#"{"items":[],"has_next":true}"#).unwrap();
        assert!(second.has_next);
    }

    #[test]
    fn rejects_wrong_types_for_contract_fields() {
        assert!(serde_json::from_str::<ContentSummary>(r#"{"id":"x","title":42}"#).is_err());
        assert!(
            serde_json::from_str::<ContentSummary>(r#"{"id":"x","title":"x","poster":42}"#)
                .is_err()
        );
        assert!(
            serde_json::from_str::<ContentSummary>(r#"{"id":"x","title":"x","banner":42}"#)
                .is_err()
        );
        assert!(serde_json::from_str::<ContentSummary>(r#"{"id":null,"title":"x"}"#).is_err());
        assert!(
            serde_json::from_str::<Page<ContentSummary>>(r#"{"items":[],"has_next":"yes"}"#)
                .is_err()
        );
        assert!(
            serde_json::from_str::<ContentDetails>(r#"{"id":"x","title":"x","genres":"action"}"#)
                .is_err()
        );
        assert!(
            serde_json::from_str::<ContentDetails>(
                r#"{"id":"x","title":"x","episodes":[{"title":"no id"}]}"#
            )
            .is_err()
        );
        assert!(
            serde_json::from_str::<ContentDetails>(
                r#"{"id":"x","title":"x","episodes":{"id":"1"}}"#
            )
            .is_err()
        );
        assert!(serde_json::from_str::<Episode>(r#"{"id":"x","number":"10"}"#).is_err());
        assert!(
            serde_json::from_str::<MediaSource>(
                r#"{"url":"https://cdn.example/video.m3u8","headers":{"referer":1}}"#
            )
            .is_err()
        );
    }

    #[test]
    fn rejects_non_finite_episode_numbers() {
        assert!(serde_json::from_str::<Episode>(r#"{"id":"x","number":1e999}"#).is_err());
    }

    #[test]
    fn rejects_missing_required_fields() {
        assert!(serde_json::from_str::<ContentSummary>(r#"{"id":"x"}"#).is_err());
        assert!(serde_json::from_str::<ContentSummary>(r#"{"title":"x"}"#).is_err());
        assert!(serde_json::from_str::<Page<ContentSummary>>(r#"{"has_next":true}"#).is_err());
        assert!(serde_json::from_str::<MediaSource>(r#"{"label":"x"}"#).is_err());
        assert!(serde_json::from_str::<ContentSummary>(r#"{"id":true,"title":"x"}"#).is_err());
    }
}
