use crate::api::types::{ContentKind, ProgressKind};
use crate::persistence;

pub use crate::persistence::bookmarks::Bookmark;
pub use crate::persistence::progress::ContentProgress;

/// Open the application's persistent database.
pub fn init_persistence(database_path: String) -> Result<(), String> {
    persistence::initialize(database_path).map_err(|error| error.to_string())
}

/// Insert or update a string preference.
pub fn set_preference(key: String, value: String) -> Result<(), String> {
    let database =
        persistence::instance().ok_or_else(|| "Persistence is not initialized".to_owned())?;
    database
        .set_preference(&key, &value)
        .map_err(|error| error.to_string())
}

/// Read a preference, returning None when the key does not exist.
pub fn get_preference(key: String) -> Result<Option<String>, String> {
    let database =
        persistence::instance().ok_or_else(|| "Persistence is not initialized".to_owned())?;
    database
        .get_preference(&key)
        .map_err(|error| error.to_string())
}

/// Delete a preference. Deleting a missing key is a successful no-op.
pub fn delete_preference(key: String) -> Result<(), String> {
    let database =
        persistence::instance().ok_or_else(|| "Persistence is not initialized".to_owned())?;
    database
        .delete_preference(&key)
        .map_err(|error| error.to_string())
}

/// Save a title and the metadata required to display it when its source is unavailable.
pub fn add_bookmark(
    content_kind: ContentKind,
    extension_id: String,
    content_id: String,
    title: String,
    poster: Option<String>,
    url: Option<String>,
) -> Result<(), String> {
    let database =
        persistence::instance().ok_or_else(|| "Persistence is not initialized".to_owned())?;
    database
        .add_bookmark(
            content_kind,
            &extension_id,
            &content_id,
            &title,
            poster.as_deref(),
            url.as_deref(),
        )
        .map_err(|error| error.to_string())
}

/// Return all saved titles, newest first.
pub fn list_bookmarks() -> Result<Vec<Bookmark>, String> {
    let database =
        persistence::instance().ok_or_else(|| "Persistence is not initialized".to_owned())?;
    database.list_bookmarks().map_err(|error| error.to_string())
}

/// Check whether a title is saved.
pub fn is_bookmarked(
    content_kind: ContentKind,
    extension_id: String,
    content_id: String,
) -> Result<bool, String> {
    let database =
        persistence::instance().ok_or_else(|| "Persistence is not initialized".to_owned())?;
    database
        .is_bookmarked(content_kind, &extension_id, &content_id)
        .map_err(|error| error.to_string())
}

/// Remove a saved title. Removing a missing title is a successful no-op.
pub fn remove_bookmark(
    content_kind: ContentKind,
    extension_id: String,
    content_id: String,
) -> Result<(), String> {
    let database =
        persistence::instance().ok_or_else(|| "Persistence is not initialized".to_owned())?;
    database
        .remove_bookmark(content_kind, &extension_id, &content_id)
        .map_err(|error| error.to_string())
}

/// Save or update the latest position for an episode or chapter.
pub fn save_progress(progress: ContentProgress) -> Result<(), String> {
    let database =
        persistence::instance().ok_or_else(|| "Persistence is not initialized".to_owned())?;
    database
        .save_progress(&progress)
        .map_err(|error| error.to_string())
}

/// Read progress for one episode or chapter.
pub fn get_progress(
    kind: ProgressKind,
    extension_id: String,
    content_id: String,
    entry_id: String,
) -> Result<Option<ContentProgress>, String> {
    let database =
        persistence::instance().ok_or_else(|| "Persistence is not initialized".to_owned())?;
    database
        .get_progress(kind, &extension_id, &content_id, &entry_id)
        .map_err(|error| error.to_string())
}

/// Read the most recently updated episode or chapter for a title.
pub fn get_latest_progress(
    kind: ProgressKind,
    extension_id: String,
    content_id: String,
) -> Result<Option<ContentProgress>, String> {
    let database =
        persistence::instance().ok_or_else(|| "Persistence is not initialized".to_owned())?;
    database
        .get_latest_progress(kind, &extension_id, &content_id)
        .map_err(|error| error.to_string())
}

/// Delete progress for one episode or chapter.
pub fn delete_progress(
    kind: ProgressKind,
    extension_id: String,
    content_id: String,
    entry_id: String,
) -> Result<(), String> {
    let database =
        persistence::instance().ok_or_else(|| "Persistence is not initialized".to_owned())?;
    database
        .delete_progress(kind, &extension_id, &content_id, &entry_id)
        .map_err(|error| error.to_string())
}
