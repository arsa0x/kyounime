use crate::api::types::ContentKind;

use super::{Persistence, PersistenceError};

/// A saved title and the metadata needed to display it without its source.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Bookmark {
    pub content_kind: ContentKind,
    pub extension_id: String,
    pub content_id: String,
    pub title: String,
    pub poster: Option<String>,
    pub url: Option<String>,
}

impl Persistence {
    /// Save a title. Repeated saves of the same source identity are a no-op.
    pub fn add_bookmark(
        &self,
        content_kind: ContentKind,
        extension_id: &str,
        content_id: &str,
        title: &str,
        poster: Option<&str>,
        url: Option<&str>,
    ) -> Result<(), PersistenceError> {
        self.db.execute(
            "
            INSERT INTO bookmarks (
                content_kind, extension_id, content_id, title, poster, url
            )
            VALUES ($1, $2, $3, $4, $5, $6)
            ON CONFLICT (content_kind, extension_id, content_id) DO NOTHING
            ",
            (
                kind_to_storage(content_kind),
                extension_id,
                content_id,
                title,
                poster.unwrap_or_default(),
                url.unwrap_or_default(),
            ),
        )?;

        Ok(())
    }

    /// Return all saved titles, newest first.
    pub fn list_bookmarks(&self) -> Result<Vec<Bookmark>, PersistenceError> {
        let rows = self.db.query(
            "
            SELECT content_kind, extension_id, content_id, title, poster, url
            FROM bookmarks
            ORDER BY id DESC
            ",
            (),
        )?;

        let mut bookmarks = Vec::new();
        for row in rows {
            let row = row?;
            let kind = row.get::<String>(0)?;
            bookmarks.push(Bookmark {
                content_kind: storage_to_kind(&kind),
                extension_id: row.get::<String>(1)?,
                content_id: row.get::<String>(2)?,
                title: row.get::<String>(3)?,
                poster: non_empty(row.get::<String>(4)?),
                url: non_empty(row.get::<String>(5)?),
            });
        }

        Ok(bookmarks)
    }

    /// Check whether a title is saved.
    pub fn is_bookmarked(
        &self,
        content_kind: ContentKind,
        extension_id: &str,
        content_id: &str,
    ) -> Result<bool, PersistenceError> {
        let rows = self.db.query(
            "
            SELECT id FROM bookmarks
            WHERE content_kind = $1 AND extension_id = $2 AND content_id = $3
            ",
            (kind_to_storage(content_kind), extension_id, content_id),
        )?;

        Ok(rows.into_iter().next().is_some())
    }

    /// Remove a saved title. Removing a missing title is a successful no-op.
    pub fn remove_bookmark(
        &self,
        content_kind: ContentKind,
        extension_id: &str,
        content_id: &str,
    ) -> Result<(), PersistenceError> {
        self.db.execute(
            "
            DELETE FROM bookmarks
            WHERE content_kind = $1 AND extension_id = $2 AND content_id = $3
            ",
            (kind_to_storage(content_kind), extension_id, content_id),
        )?;

        Ok(())
    }
}

fn kind_to_storage(kind: ContentKind) -> &'static str {
    match kind {
        ContentKind::Anime => "anime",
        ContentKind::Manga => "manga",
    }
}

fn storage_to_kind(value: &str) -> ContentKind {
    match value {
        "manga" => ContentKind::Manga,
        _ => ContentKind::Anime,
    }
}

fn non_empty(value: String) -> Option<String> {
    (!value.is_empty()).then_some(value)
}

#[cfg(test)]
mod tests {
    use tempfile::tempdir;

    use crate::api::types::ContentKind;

    use super::super::Persistence;

    fn open_database() -> (tempfile::TempDir, Persistence) {
        let directory = tempdir().expect("temporary directory should be created");
        let path = directory.path().join("bookmarks.db");
        let database = Persistence::open(path).expect("database should open");

        (directory, database)
    }

    #[test]
    fn add_and_list_bookmark() {
        let (_directory, database) = open_database();

        database
            .add_bookmark(
                ContentKind::Anime,
                "otakudesu",
                "naruto",
                "Naruto",
                Some("https://example.com/poster.jpg"),
                Some("https://example.com/naruto"),
            )
            .expect("bookmark should be saved");

        let bookmarks = database.list_bookmarks().expect("bookmarks should load");
        assert_eq!(bookmarks.len(), 1);
        assert_eq!(bookmarks[0].content_kind, ContentKind::Anime);
        assert_eq!(bookmarks[0].extension_id, "otakudesu");
        assert_eq!(bookmarks[0].content_id, "naruto");
        assert_eq!(bookmarks[0].title, "Naruto");
        assert_eq!(
            bookmarks[0].poster.as_deref(),
            Some("https://example.com/poster.jpg")
        );
        assert_eq!(
            bookmarks[0].url.as_deref(),
            Some("https://example.com/naruto")
        );
    }

    #[test]
    fn duplicate_bookmark_is_ignored() {
        let (_directory, database) = open_database();

        for _ in 0..2 {
            database
                .add_bookmark(
                    ContentKind::Anime,
                    "otakudesu",
                    "naruto",
                    "Naruto",
                    None,
                    None,
                )
                .expect("saving bookmark should succeed");
        }

        assert_eq!(
            database
                .list_bookmarks()
                .expect("bookmarks should load")
                .len(),
            1
        );
    }

    #[test]
    fn same_content_id_from_different_sources_is_distinct() {
        let (_directory, database) = open_database();

        database
            .add_bookmark(ContentKind::Anime, "source-a", "one", "A", None, None)
            .expect("first bookmark should save");
        database
            .add_bookmark(ContentKind::Anime, "source-b", "one", "B", None, None)
            .expect("second bookmark should save");

        assert_eq!(
            database
                .list_bookmarks()
                .expect("bookmarks should load")
                .len(),
            2
        );
    }

    #[test]
    fn anime_and_manga_identities_are_distinct() {
        let (_directory, database) = open_database();

        database
            .add_bookmark(ContentKind::Anime, "source", "one", "Anime", None, None)
            .expect("anime bookmark should save");
        database
            .add_bookmark(ContentKind::Manga, "source", "one", "Manga", None, None)
            .expect("manga bookmark should save");

        assert_eq!(
            database
                .list_bookmarks()
                .expect("bookmarks should load")
                .len(),
            2
        );
    }

    #[test]
    fn remove_bookmark_and_check_state() {
        let (_directory, database) = open_database();

        database
            .add_bookmark(ContentKind::Manga, "komiku", "one", "Title", None, None)
            .expect("bookmark should save");
        assert!(
            database
                .is_bookmarked(ContentKind::Manga, "komiku", "one")
                .expect("state should load")
        );

        database
            .remove_bookmark(ContentKind::Manga, "komiku", "one")
            .expect("bookmark should be removed");

        assert!(
            !database
                .is_bookmarked(ContentKind::Manga, "komiku", "one")
                .expect("state should load")
        );
        assert!(
            database
                .list_bookmarks()
                .expect("bookmarks should load")
                .is_empty()
        );
    }

    #[test]
    fn bookmark_survives_database_reopen() {
        let directory = tempdir().expect("temporary directory should be created");
        let path = directory.path().join("bookmarks.db");

        {
            let database = Persistence::open(&path).expect("database should open");
            database
                .add_bookmark(
                    ContentKind::Anime,
                    "otakudesu",
                    "naruto",
                    "Naruto",
                    None,
                    None,
                )
                .expect("bookmark should save");
        }

        let reopened = Persistence::open(&path).expect("database should reopen");
        assert_eq!(
            reopened
                .list_bookmarks()
                .expect("bookmarks should load")
                .len(),
            1
        );
    }
}
