use crate::api::types::ProgressKind;

use super::{Persistence, PersistenceError};

/// The latest saved position for one episode or chapter.
#[derive(Debug, Clone, PartialEq)]
pub struct ContentProgress {
    pub kind: ProgressKind,
    pub extension_id: String,
    pub content_id: String,
    pub entry_id: String,
    pub content_title: String,
    pub entry_title: String,
    pub position_ms: i64,
    pub duration_ms: i64,
    pub scroll_offset: f64,
    pub is_completed: bool,
    /// ISO-8601 timestamp supplied by the application.
    pub updated_at: String,
}

impl Persistence {
    pub fn save_progress(&self, progress: &ContentProgress) -> Result<(), PersistenceError> {
        self.db.execute(
            "
            INSERT INTO content_progress (
                content_kind, extension_id, content_id, entry_id,
                content_title, entry_title, position_ms, duration_ms,
                scroll_offset, is_completed, updated_at
            )
            VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11)
            ON CONFLICT (content_kind, extension_id, content_id, entry_id)
            DO UPDATE SET
                content_title = EXCLUDED.content_title,
                entry_title = EXCLUDED.entry_title,
                position_ms = EXCLUDED.position_ms,
                duration_ms = EXCLUDED.duration_ms,
                scroll_offset = EXCLUDED.scroll_offset,
                is_completed = EXCLUDED.is_completed,
                updated_at = EXCLUDED.updated_at
            ",
            (
                kind_to_storage(progress.kind),
                &progress.extension_id,
                &progress.content_id,
                &progress.entry_id,
                &progress.content_title,
                &progress.entry_title,
                progress.position_ms.max(0),
                progress.duration_ms.max(0),
                progress.scroll_offset.max(0.0),
                if progress.is_completed { 1_i64 } else { 0_i64 },
                &progress.updated_at,
            ),
        )?;
        Ok(())
    }

    pub fn get_progress(
        &self,
        kind: ProgressKind,
        extension_id: &str,
        content_id: &str,
        entry_id: &str,
    ) -> Result<Option<ContentProgress>, PersistenceError> {
        let rows = self.db.query(
            "
            SELECT content_kind, extension_id, content_id, entry_id,
                   content_title, entry_title, position_ms, duration_ms,
                   scroll_offset, is_completed, updated_at
            FROM content_progress
            WHERE content_kind = $1 AND extension_id = $2
              AND content_id = $3 AND entry_id = $4
            LIMIT 1
            ",
            (kind_to_storage(kind), extension_id, content_id, entry_id),
        )?;
        let Some(row) = rows.into_iter().next() else {
            return Ok(None);
        };
        let row = row?;
        Ok(Some(row_to_progress(row)?))
    }

    pub fn get_latest_progress(
        &self,
        kind: ProgressKind,
        extension_id: &str,
        content_id: &str,
    ) -> Result<Option<ContentProgress>, PersistenceError> {
        let rows = self.db.query(
            "
            SELECT content_kind, extension_id, content_id, entry_id,
                   content_title, entry_title, position_ms, duration_ms,
                   scroll_offset, is_completed, updated_at
            FROM content_progress
            WHERE content_kind = $1 AND extension_id = $2 AND content_id = $3
            ORDER BY updated_at DESC
            LIMIT 1
            ",
            (kind_to_storage(kind), extension_id, content_id),
        )?;
        let Some(row) = rows.into_iter().next() else {
            return Ok(None);
        };
        let row = row?;
        Ok(Some(row_to_progress(row)?))
    }

    pub fn delete_progress(
        &self,
        kind: ProgressKind,
        extension_id: &str,
        content_id: &str,
        entry_id: &str,
    ) -> Result<(), PersistenceError> {
        self.db.execute(
            "
            DELETE FROM content_progress
            WHERE content_kind = $1 AND extension_id = $2
              AND content_id = $3 AND entry_id = $4
            ",
            (kind_to_storage(kind), extension_id, content_id, entry_id),
        )?;
        Ok(())
    }
}

fn kind_to_storage(kind: ProgressKind) -> &'static str {
    match kind {
        ProgressKind::Watch => "watch",
        ProgressKind::Read => "read",
    }
}

fn storage_to_kind(value: &str) -> ProgressKind {
    match value {
        "read" => ProgressKind::Read,
        _ => ProgressKind::Watch,
    }
}

fn row_to_progress(row: stoolap::ResultRow) -> Result<ContentProgress, PersistenceError> {
    Ok(ContentProgress {
        kind: storage_to_kind(&row.get::<String>(0)?),
        extension_id: row.get::<String>(1)?,
        content_id: row.get::<String>(2)?,
        entry_id: row.get::<String>(3)?,
        content_title: row.get::<String>(4)?,
        entry_title: row.get::<String>(5)?,
        position_ms: row.get::<i64>(6)?,
        duration_ms: row.get::<i64>(7)?,
        scroll_offset: row.get::<f64>(8)?,
        is_completed: row.get::<i64>(9)? != 0,
        updated_at: row.get::<String>(10)?,
    })
}

#[cfg(test)]
mod tests {
    use tempfile::tempdir;

    use crate::api::types::ProgressKind;

    use super::{super::Persistence, ContentProgress};

    fn open_database() -> (tempfile::TempDir, Persistence) {
        let directory = tempdir().expect("temporary directory should be created");
        let database =
            Persistence::open(directory.path().join("progress.db")).expect("database should open");
        (directory, database)
    }

    fn record(entry_id: &str, position_ms: i64, updated_at: &str) -> ContentProgress {
        ContentProgress {
            kind: ProgressKind::Watch,
            extension_id: "source-a".into(),
            content_id: "anime-a".into(),
            entry_id: entry_id.into(),
            content_title: "Example".into(),
            entry_title: format!("Episode {entry_id}"),
            position_ms,
            duration_ms: 240_000,
            scroll_offset: 0.0,
            is_completed: false,
            updated_at: updated_at.into(),
        }
    }

    #[test]
    fn saves_and_restores_progress() {
        let (_directory, database) = open_database();
        let progress = record("episode-1", 12_000, "2026-12-15T10:00:00Z");
        database
            .save_progress(&progress)
            .expect("progress should save");

        let restored = database
            .get_progress(ProgressKind::Watch, "source-a", "anime-a", "episode-1")
            .expect("progress should load")
            .expect("saved progress should exist");

        assert_eq!(restored, progress);
    }

    #[test]
    fn updates_existing_progress_instead_of_duplicating() {
        let (_directory, database) = open_database();
        database
            .save_progress(&record("episode-1", 10_000, "2026-12-15T10:00:00Z"))
            .expect("initial progress should save");
        database
            .save_progress(&record("episode-1", 25_000, "2026-12-15T10:01:00Z"))
            .expect("updated progress should save");

        let restored = database
            .get_progress(ProgressKind::Watch, "source-a", "anime-a", "episode-1")
            .expect("progress should load")
            .expect("progress should exist");
        assert_eq!(restored.position_ms, 25_000);
    }

    #[test]
    fn latest_progress_is_scoped_to_content_and_kind() {
        let (_directory, database) = open_database();
        database
            .save_progress(&record("episode-1", 10_000, "2026-12-15T10:00:00Z"))
            .expect("first progress should save");
        database
            .save_progress(&record("episode-2", 20_000, "2026-12-15T10:02:00Z"))
            .expect("second progress should save");

        let latest = database
            .get_latest_progress(ProgressKind::Watch, "source-a", "anime-a")
            .expect("latest progress should load")
            .expect("latest progress should exist");
        assert_eq!(latest.entry_id, "episode-2");
        assert_eq!(latest.position_ms, 20_000);
        assert!(
            database
                .get_latest_progress(ProgressKind::Read, "source-a", "anime-a")
                .expect("reading progress should load")
                .is_none()
        );
    }

    #[test]
    fn deletes_only_the_matching_entry() {
        let (_directory, database) = open_database();
        database
            .save_progress(&record("episode-1", 10_000, "2026-12-15T10:00:00Z"))
            .expect("first progress should save");
        database
            .save_progress(&record("episode-2", 20_000, "2026-12-15T10:01:00Z"))
            .expect("second progress should save");

        database
            .delete_progress(ProgressKind::Watch, "source-a", "anime-a", "episode-1")
            .expect("progress should delete");

        assert!(
            database
                .get_progress(ProgressKind::Watch, "source-a", "anime-a", "episode-1")
                .expect("deleted progress should query")
                .is_none()
        );
        assert!(
            database
                .get_progress(ProgressKind::Watch, "source-a", "anime-a", "episode-2")
                .expect("remaining progress should query")
                .is_some()
        );
    }
}
