use crate::persistence;

pub fn init_persistence(database_path: String) -> Result<(), String> {
    persistence::initialize(database_path).map_err(|error| error.to_string())
}
