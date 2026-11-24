//! The data extensions return, validated on the Rust side.
//!
//! Extension scripts are third-party code, so everything they return is
//! deserialized into these types and rejected if a required field is missing
//! or has the wrong type. Unknown extra fields are ignored. Field names are
//! `snake_case` in JavaScript, matching `types/extension.d.ts`.

use std::collections::BTreeMap;

use serde::{Deserialize, Deserializer, Serialize};
use typeshare::typeshare;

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
#[typeshare]
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Page<T> {
    pub items: Vec<T>,
    #[serde(default)]
    pub has_next: bool,
}

/// A title in a listing (ongoing, trending, search results).
#[typeshare]
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct ContentSummary {
    #[serde(deserialize_with = "id_from_string_or_number")]
    pub id: String,
    pub title: String,
    #[serde(default)]
    pub cover: Option<String>,
    /// The page on the original website, if any.
    #[serde(default)]
    pub url: Option<String>,
}

#[typeshare]
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct ContentDetails {
    #[serde(deserialize_with = "id_from_string_or_number")]
    pub id: String,
    pub title: String,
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
}

/// An anime episode or a manga chapter.
#[typeshare]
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

/// A playable stream (anime) or a page image (manga).
#[typeshare]
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct MediaSource {
    pub url: String,
    /// For example "720p" or "Server 2".
    #[serde(default)]
    pub label: Option<String>,
    /// Headers the player or image loader must send, such as `referer`.
    #[typeshare(serialized_as = "HashMap<String, String>")]
    #[serde(default)]
    pub headers: BTreeMap<String, String>,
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
        assert!(!page.has_next);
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
