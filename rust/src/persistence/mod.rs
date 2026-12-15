use std::sync::OnceLock;
use std::{collections::BTreeSet, fs, path::Path};

use stoolap::Database;
use thiserror::Error;
use url::Url;

pub mod preferences;

static INSTANCE: OnceLock<Persistence> = OnceLock::new();
const INITIAL_MIGRATION: Migration = Migration {
    version: 1,
    name: "initial",
    sql: include_str!("migrations/0001_initial.sql"),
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

        for row in self.db.query("SELECT version FROM schema_migrations", ())? {
            let row = row?;
            applied.insert(row.get::<i64>(0)?);
        }

        let migrations = [INITIAL_MIGRATION];

        for migration in migrations {
            if applied.contains(&migration.version) {
                continue;
            }

            // Stoolap currently does not support DDL statements inside transactions.
            // Run the schema changes first, then record the migration version.
            let mut tx = self.db.begin()?;
            tx.execute(
                "INSERT INTO schema_migrations (version, name) VALUES ($1, $2)",
                (migration.version, migration.name),
            )?;
            self.db.execute(migration.sql, ())?;
            tx.commit()?;
        }

        Ok(())
    }
}
