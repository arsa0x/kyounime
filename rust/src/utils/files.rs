use std::path::PathBuf;

use crate::extension::error::{Error, Result};
use crate::extension::package::MAX_PACKAGE_BYTES;

/// Read a zip from disk without loading something absurdly large into memory.
pub(crate) async fn read_package(path: String) -> Result<Vec<u8>> {
    tokio::task::spawn_blocking(move || {
        let path = PathBuf::from(path);

        if std::fs::metadata(&path)?.len() > MAX_PACKAGE_BYTES as u64 {
            return Err(Error::Package(format!(
                "the zip is larger than {} MiB",
                MAX_PACKAGE_BYTES / 1024 / 1024
            )));
        }

        Ok(std::fs::read(&path)?)
    })
    .await
    .map_err(|e| Error::Io(format!("background task failed: {e}")))?
}
