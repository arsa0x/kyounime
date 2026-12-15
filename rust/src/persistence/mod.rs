use std::sync::OnceLock;
use std::{collections::BTreeSet, fs, path::Path};

use stoolap::Database;
use thiserror::Error;
use url::Url;

pub mod bookmarks;
pub mod preferences;
pub mod progress;

static INSTANCE: OnceLock<Persistence> = OnceLock::new();
const INITIAL_MIGRATION: Migration = Migration {
    version: 1,
    name: "initial",
    sql: include_str!("migrations/0001_initial.sql"),
};
const BOOKMARKS_MIGRATION: Migration = Migration {
    version: 2,
    name: "bookmarks",
    sql: include_str!("migrations/0002_bookmarks.sql"),
};
const CONTENT_PROGRESS_MIGRATION: Migration = Migration {
    version: 3,
    name: "content_progress",
    sql: include_str!("migrations/0003_content_progress.sql"),
};

pub fn initialize(database_path: impl AsRef<Path>) -> Result<(), PersistenceError> {
    if INSTANCE.get().is_some() {
        return Ok(());
    }

    let persistence = Persistence::open(database_path)?;

    let _ = INSTANCE.set(persistence);

    Ok(())
}

pub fn instance() -> Option<&'static Persistence> {
    INSTANCE.get()
}

struct Migration {
    version: i64,
    name: &'static str,
    sql: &'static str,
}

#[derive(Debug, Error)]
pub enum PersistenceError {
    #[error("Failed to prepare database directory: {0}")]
    Io(#[from] std::io::Error),

    #[error("Invalid database path")]
    InvalidPath,

    #[error("Database error: {0}")]
    Database(#[from] stoolap::Error),
}

pub struct Persistence {
    db: Database,
}

impl Persistence {
    pub fn open(database_path: impl AsRef<Path>) -> Result<Self, PersistenceError> {
        let database_path = database_path.as_ref();

        if let Some(parent) = database_path.parent()
            && !parent.as_os_str().is_empty()
        {
            fs::create_dir_all(parent)?;
        }

        let database_path = if database_path.exists() {
            database_path.canonicalize()?
        } else {
            let parent = database_path
                .parent()
                .ok_or(PersistenceError::InvalidPath)?
                .canonicalize()?;

            let file_name = database_path
                .file_name()
                .ok_or(PersistenceError::InvalidPath)?;

            parent.join(file_name)
        };

        let dsn = Url::from_file_path(&database_path).map_err(|_| PersistenceError::InvalidPath)?;

        let db = Database::open(dsn.as_str())?;

        let persistence = Self { db };
        persistence.run_migrations()?;

        Ok(persistence)
    }

    fn run_migrations(&self) -> Result<(), PersistenceError> {
        self.db.execute(
            "
            CREATE TABLE IF NOT EXISTS schema_migrations (
                version INTEGER PRIMARY KEY,
                name TEXT NOT NULL
            )
            ",
            (),
        )?;

        let mut applied = BTreeSet::new();

        for row in self
            .db
            .query("SELECT version FROM schema_migrations ORDER BY version", ())?
        {
            let row = row?;
            applied.insert(row.get::<i64>(0)?);
        }

        let migrations = [
            INITIAL_MIGRATION,
            BOOKMARKS_MIGRATION,
            CONTENT_PROGRESS_MIGRATION,
        ];

        for migration in migrations {
            if applied.contains(&migration.version) {
                continue;
            }

            // Stoolap does not support DDL statements inside transactions.
            // Migration SQL must be idempotent in case recording its version fails.
            self.db.execute(migration.sql, ())?;

            let mut tx = self.db.begin()?;
            tx.execute(
                "INSERT INTO schema_migrations (version, name) VALUES ($1, $2)",
                (migration.version, migration.name),
            )?;
            tx.commit()?;
        }

        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use stoolap::Database;
    use tempfile::tempdir;
    use url::Url;

    use super::Persistence;

    #[test]
    fn fresh_database_applies_initial_migration() {
        let directory = tempdir().expect("temporary directory should be created");
        let path = directory.path().join("kyounime.db");
        let database = Persistence::open(&path).expect("database should initialize");

        database
            .set_preference("startup", "ready")
            .expect("initial schema should be available");

        assert_eq!(
            database
                .get_preference("startup")
                .expect("preference should be readable"),
            Some("ready".to_owned())
        );

        let mut versions = database
            .db
            .query("SELECT version FROM schema_migrations ORDER BY version", ())
            .expect("migration history should be queryable");
        let first_row = versions
            .next()
            .expect("migration history should contain a row")
            .expect("migration row should be valid");
        assert_eq!(
            first_row
                .get::<i64>(0)
                .expect("migration version should be an integer"),
            1
        );
        let second_row = versions
            .next()
            .expect("bookmark migration should be recorded")
            .expect("migration row should be valid");
        assert_eq!(
            second_row
                .get::<i64>(0)
                .expect("migration version should be an integer"),
            2
        );
        let third_row = versions
            .next()
            .expect("content progress migration should be recorded")
            .expect("migration row should be valid");
        assert_eq!(
            third_row
                .get::<i64>(0)
                .expect("migration version should be an integer"),
            3
        );
        assert!(versions.next().is_none());
    }

    #[test]
    fn reopening_database_preserves_values_and_does_not_reapply_migration() {
        let directory = tempdir().expect("temporary directory should be created");
        let path = directory.path().join("kyounime.db");

        {
            let database = Persistence::open(&path).expect("database should initialize");
            database
                .set_preference("source.anime.trending", "otakudesu")
                .expect("source preference should be stored");
        }

        let reopened = Persistence::open(&path).expect("existing database should reopen");

        assert_eq!(
            reopened
                .get_preference("source.anime.trending")
                .expect("stored preference should be readable"),
            Some("otakudesu".to_owned())
        );

        let mut versions = reopened
            .db
            .query("SELECT version FROM schema_migrations ORDER BY version", ())
            .expect("migration history should be queryable");
        let first_row = versions
            .next()
            .expect("migration history should contain a row")
            .expect("migration row should be valid");
        assert_eq!(
            first_row
                .get::<i64>(0)
                .expect("migration version should be an integer"),
            1
        );
        let second_row = versions
            .next()
            .expect("bookmark migration should be recorded")
            .expect("migration row should be valid");
        assert_eq!(
            second_row
                .get::<i64>(0)
                .expect("migration version should be an integer"),
            2
        );
        let third_row = versions
            .next()
            .expect("content progress migration should be recorded")
            .expect("migration row should be valid");
        assert_eq!(
            third_row
                .get::<i64>(0)
                .expect("migration version should be an integer"),
            3
        );
        assert!(versions.next().is_none());
    }

    #[test]
    fn migration_upgrades_legacy_database_without_losing_preferences() {
        let directory = tempdir().expect("temporary directory should be created");
        let path = directory.path().join("kyounime.db");
        let dsn = Url::from_file_path(&path).expect("temporary database path should be valid");

        {
            let legacy = Database::open(dsn.as_str()).expect("legacy database should be created");

            legacy
                .execute(
                    "
                    CREATE TABLE schema_migrations (
                        version INTEGER PRIMARY KEY,
                        name TEXT NOT NULL
                    )
                    ",
                    (),
                )
                .expect("legacy migration history should be created");
            legacy
                .execute(
                    "INSERT INTO schema_migrations (version, name) VALUES (0, 'legacy')",
                    (),
                )
                .expect("legacy migration version should be recorded");
            legacy
                .execute(
                    "
                    CREATE TABLE preferences (
                        id INTEGER PRIMARY KEY AUTO_INCREMENT,
                        preference_key TEXT NOT NULL UNIQUE,
                        value TEXT NOT NULL
                    )
                    ",
                    (),
                )
                .expect("legacy preferences table should be created");
            legacy
                .execute(
                    "INSERT INTO preferences (preference_key, value) VALUES ($1, $2)",
                    ("source.anime.trending", "otakudesu"),
                )
                .expect("legacy preference should be stored");
        }

        let upgraded = Persistence::open(&path).expect("legacy database should be upgraded");

        assert_eq!(
            upgraded
                .get_preference("source.anime.trending")
                .expect("legacy preference should remain readable"),
            Some("otakudesu".to_owned())
        );

        let mut versions = upgraded
            .db
            .query("SELECT version FROM schema_migrations ORDER BY version", ())
            .expect("migration history should be queryable");
        let legacy_version = versions
            .next()
            .expect("legacy migration version should remain")
            .expect("legacy migration row should be valid");
        assert_eq!(
            legacy_version
                .get::<i64>(0)
                .expect("legacy version should be an integer"),
            0
        );

        let initial_version = versions
            .next()
            .expect("initial migration version should be recorded")
            .expect("initial migration row should be valid");
        assert_eq!(
            initial_version
                .get::<i64>(0)
                .expect("initial version should be an integer"),
            1
        );

        let bookmarks_version = versions
            .next()
            .expect("bookmark migration version should be recorded")
            .expect("migration row should be valid");
        assert_eq!(
            bookmarks_version
                .get::<i64>(0)
                .expect("bookmark migration version should be an integer"),
            2
        );

        let progress_version = versions
            .next()
            .expect("content progress migration version should be recorded")
            .expect("migration row should be valid");
        assert_eq!(
            progress_version
                .get::<i64>(0)
                .expect("content progress migration version should be an integer"),
            3
        );
        assert!(versions.next().is_none());
    }
}
