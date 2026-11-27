//! The one `ExtensionManager` the app uses, created by `init_extensions`.

use std::sync::OnceLock;
use std::time::Duration;

use crate::api::types::{ExtensionError, ExtensionsConfig};
use crate::extension::manager::{ExtensionManager, ManagerConfig};
use crate::media::MediaResolverRegistry;

static MANAGER: OnceLock<ExtensionManager> = OnceLock::new();
static MEDIA: OnceLock<MediaResolverRegistry> = OnceLock::new();

/// Create the manager. Calling it again is a harmless no-op that keeps the
/// first configuration: Flutter's hot restart re-runs `main()` but does not
/// reset Rust's state, so initialization has to tolerate repeats.
pub(crate) fn initialize(config: ExtensionsConfig) -> Result<(), ExtensionError> {
    if MANAGER.get().is_some() {
        return Ok(());
    }

    let manager = ExtensionManager::open(ManagerConfig {
        max_live: config.max_running.max(1) as usize,
        idle_timeout: Duration::from_secs(config.idle_timeout_secs.into()),
        call_timeout: Duration::from_secs(config.call_timeout_secs.max(1).into()),
        ..ManagerConfig::new(config.root_dir)
    })?;

    // If another thread won the race, its manager is equivalent; drop ours.
    let _ = MANAGER.set(manager);

    Ok(())
}

pub(crate) fn manager() -> Result<&'static ExtensionManager, ExtensionError> {
    MANAGER.get().ok_or_else(ExtensionError::not_initialized)
}

/// The shared media resolvers. Needs no initialization, so resolving works
/// before (or without) `init_extensions`.
pub(crate) fn media_resolvers() -> &'static MediaResolverRegistry {
    MEDIA.get_or_init(MediaResolverRegistry::new)
}
