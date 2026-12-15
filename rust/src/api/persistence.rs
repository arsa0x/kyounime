use crate::persistence;

/// Open the application's persistent database.
pub fn init_persistence(database_path: String) -> Result<(), String> {
    persistence::initialize(database_path).map_err(|error| error.to_string())
}

/// Insert or update a string preference.
pub fn set_preference(key: String, value: String) -> Result<(), String> {
    let database = persistence::instance()
        .ok_or_else(|| "Persistence is not initialized".to_owned())?;

    database
        .set_preference(&key, &value)
        .map_err(|error| error.to_string())
}

/// Read a preference, returning None when the key does not exist.
pub fn get_preference(key: String) -> Result<Option<String>, String> {
    let database = persistence::instance()
        .ok_or_else(|| "Persistence is not initialized".to_owned())?;

    database
        .get_preference(&key)
        .map_err(|error| error.to_string())
}

/// Delete a preference. Deleting a missing key is a successful no-op.
pub fn delete_preference(key: String) -> Result<(), String> {
    let database = persistence::instance()
        .ok_or_else(|| "Persistence is not initialized".to_owned())?;

    database
        .delete_preference(&key)
        .map_err(|error| error.to_string())
}
