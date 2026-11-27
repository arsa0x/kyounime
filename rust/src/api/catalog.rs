//! The online extension catalog: browse what is available and install it.
//!
//! Downloading happens in Rust: the package is size limited and verified
//! against the catalog's SHA-256 before anything is installed, and the app
//! never supplies a URL or checksum, only an extension id.

use flutter_rust_bridge::frb;

use super::types::*;
use crate::extension::catalog::{CatalogClient, DEFAULT_CATALOG_URL};
use crate::utils::state;

/// The official catalog's address, for apps that let users pick another one.
#[frb(sync)]
pub fn default_catalog_url() -> String {
    DEFAULT_CATALOG_URL.to_string()
}

/// Download the catalog and merge in what is installed.
///
/// `catalog_url` defaults to the official catalog and must be https. Needs a
/// network connection; failures have kind `Network` or `InvalidCatalog`.
pub async fn fetch_catalog(catalog_url: Option<String>) -> Result<CatalogListing, ExtensionError> {
    let manager = state::manager()?;
    let catalog = CatalogClient::new(catalog_url.as_deref())?.fetch().await?;

    Ok(CatalogListing {
        skipped: catalog.skipped.try_into().unwrap_or(u32::MAX),
        extensions: catalog
            .entries
            .into_iter()
            .map(|entry| {
                let installed = manager.get(&entry.id).map(|manifest| manifest.version);

                CatalogExtension::new(entry, installed)
            })
            .collect(),
    })
}

/// Install `id` from the catalog, or update it to the catalog's version.
///
/// Fails with `Network`, `ChecksumMismatch`, `Incompatible`, `InvalidCatalog`
/// (including "not in the catalog") or any install error such as
/// `InvalidPackage`. A failed install leaves the current version untouched.
pub async fn install_catalog_extension(
    catalog_url: Option<String>,
    id: String,
) -> Result<InstallResult, ExtensionError> {
    let manager = state::manager()?;
    let client = CatalogClient::new(catalog_url.as_deref())?;

    manager
        .install_from_catalog(&client, &id)
        .await
        .map(Into::into)
        .map_err(|error| ExtensionError::from(error).for_extension(&id))
}
