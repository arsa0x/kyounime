use super::{Persistence, PersistenceError};

impl Persistence {
    /// Insert a preference or replace its value when the key already exists.
    pub fn set_preference(&self, key: &str, value: &str) -> Result<(), PersistenceError> {
        self.db.execute(
            "
            INSERT INTO preferences (preference_key, value)
            VALUES ($1, $2)
            ON CONFLICT (preference_key)
            DO UPDATE SET value = EXCLUDED.value
            ",
            (key, value),
        )?;

        Ok(())
    }

    /// Return the stored value for a key, or None when it is not present.
    pub fn get_preference(&self, key: &str) -> Result<Option<String>, PersistenceError> {
        let rows = self.db.query(
            "SELECT value FROM preferences WHERE preference_key = $1",
            (key,),
        )?;

        match rows.into_iter().next() {
            Some(row) => Ok(Some(row?.get::<String>(0)?)),
            None => Ok(None),
        }
    }

    /// Remove a preference. This succeeds even when the key does not exist.
    pub fn delete_preference(&self, key: &str) -> Result<(), PersistenceError> {
        self.db.execute(
            "DELETE FROM preferences WHERE preference_key = $1",
            (key,),
        )?;

        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use tempfile::tempdir;

    use super::Persistence;

    fn open_database() -> (tempfile::TempDir, Persistence) {
        let directory = tempdir().expect("temporary directory should be created");
        let path = directory.path().join("preferences.db");
        let database = Persistence::open(path).expect("database should open");

        (directory, database)
    }

    #[test]
    fn set_then_get_returns_stored_value() {
        let (_directory, database) = open_database();

        database
            .set_preference("theme", "dark")
            .expect("preference should be stored");

        assert_eq!(
            database
                .get_preference("theme")
                .expect("preference should be readable"),
            Some("dark".to_owned())
        );
    }

    #[test]
    fn setting_existing_key_updates_value() {
        let (_directory, database) = open_database();

        database
            .set_preference("theme", "light")
            .expect("initial value should be stored");
        database
            .set_preference("theme", "dark")
            .expect("existing value should be updated");

        assert_eq!(
            database
                .get_preference("theme")
                .expect("updated value should be readable"),
            Some("dark".to_owned())
        );
    }

    #[test]
    fn delete_removes_preference() {
        let (_directory, database) = open_database();

        database
            .set_preference("theme", "dark")
            .expect("preference should be stored");
        database
            .delete_preference("theme")
            .expect("preference should be deleted");

        assert_eq!(
            database
                .get_preference("theme")
                .expect("deleted preference should be queryable"),
            None
        );
    }

    #[test]
    fn get_missing_key_returns_none() {
        let (_directory, database) = open_database();

        assert_eq!(
            database
                .get_preference("missing")
                .expect("missing preference should not be an error"),
            None
        );
    }
}
