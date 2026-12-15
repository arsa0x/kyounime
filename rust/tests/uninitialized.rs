//! Before `init_extensions`, every call must fail cleanly, not panic.

use rust_lib_kyounime::api::extensions::*;
use rust_lib_kyounime::api::types::*;

fn is_not_initialized<T: std::fmt::Debug>(result: Result<T, ExtensionError>) {
    match result {
        Err(error) => {
            assert_eq!(error.kind, ErrorKind::NotInitialized, "{error:?}");
            assert!(!error.message.is_empty());
        }
        Ok(value) => panic!("expected NotInitialized, got {value:?}"),
    }
}

#[tokio::test]
async fn everything_reports_not_initialized() {
    is_not_initialized(list_extensions());
    is_not_initialized(get_extension("x".into()));
    is_not_initialized(broken_extensions());
    is_not_initialized(list_extensions_supporting(CapabilityKind::Search, &[]));
    is_not_initialized(evict_idle_extensions());
    is_not_initialized(unload_all_extensions());
    is_not_initialized(running_extension_count());
    is_not_initialized(install_extension(vec![1, 2, 3]).await);
    is_not_initialized(uninstall_extension("x".into()).await);
    is_not_initialized(rescan_extensions().await);
    is_not_initialized(fetch_ongoing("x".into(), 1).await);
    is_not_initialized(search_extension("x".into(), "q".into(), 1).await);
    is_not_initialized(fetch_genres("x".into(), ContentKind::Anime).await);
    is_not_initialized(search_by_genre("x".into(), "g".into(), ContentKind::Anime, 1).await);
    is_not_initialized(fetch_sources("x".into(), "m".into(), "e".into()).await);
}
