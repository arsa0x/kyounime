//! Memory controls and rescanning. One sequential test: both act on every
//! running extension, so they cannot share a process with parallel tests.

mod common;

use std::time::Duration;

use common::{init, manifest, package};
use rust_lib_kyounime::api::extensions::*;
use rust_lib_kyounime::api::types::*;

#[tokio::test]
async fn memory_controls_and_rescan() {
    let root = init(1);

    install_extension(package(
        "life",
        r#"["search"]"#,
        "export default { search: () => ({ items: [] }) };",
    ))
    .await
    .unwrap();

    // -- memory --------------------------------------------------------------
    assert_eq!(
        running_extension_count().unwrap(),
        0,
        "installing starts nothing"
    );

    search_extension("life".into(), "q".into(), 1)
        .await
        .unwrap();
    assert_eq!(running_extension_count().unwrap(), 1);
    assert_eq!(evict_idle_extensions().unwrap(), 0, "still fresh");

    tokio::time::sleep(Duration::from_millis(1300)).await;
    assert_eq!(evict_idle_extensions().unwrap(), 1);
    assert_eq!(running_extension_count().unwrap(), 0);

    // It simply restarts when needed again.
    search_extension("life".into(), "q".into(), 1)
        .await
        .unwrap();
    assert_eq!(running_extension_count().unwrap(), 1);

    unload_all_extensions().unwrap();
    assert_eq!(running_extension_count().unwrap(), 0);

    // -- rescan -------------------------------------------------------------------
    let hand_made = root.join("hand-made");
    std::fs::create_dir_all(&hand_made).unwrap();
    std::fs::write(
        hand_made.join("manifest.json"),
        manifest("hand-made", "0.1.0", "anime", r#"["search"]"#, "[]"),
    )
    .unwrap();
    std::fs::write(
        hand_made.join("index.js"),
        "export default { search: () => ({ items: [{ id: '1', title: 'v1' }] }) };",
    )
    .unwrap();

    let broken = root.join("broken-one");
    std::fs::create_dir_all(&broken).unwrap();
    std::fs::write(broken.join("manifest.json"), "{ not json").unwrap();

    assert!(
        get_extension("hand-made".into()).unwrap().is_none(),
        "not seen before a rescan"
    );

    rescan_extensions().await.unwrap();

    assert!(
        get_extension("life".into()).unwrap().is_some(),
        "installed ones survive"
    );
    assert_eq!(
        get_extension("hand-made".into()).unwrap().unwrap().version,
        "0.1.0"
    );

    let problems = broken_extensions().unwrap();
    assert_eq!(problems.len(), 1);
    assert_eq!(problems[0].folder, "broken-one");
    assert!(!problems[0].error.is_empty());

    assert_eq!(
        search_extension("hand-made".into(), "q".into(), 1)
            .await
            .unwrap()
            .items[0]
            .title,
        "v1"
    );

    // Edit the script like a developer would, then rescan to pick it up.
    std::fs::write(
        hand_made.join("index.js"),
        "export default { search: () => ({ items: [{ id: '1', title: 'v2' }] }) };",
    )
    .unwrap();
    rescan_extensions().await.unwrap();

    assert_eq!(
        search_extension("hand-made".into(), "q".into(), 1)
            .await
            .unwrap()
            .items[0]
            .title,
        "v2"
    );

    // A server-side kind check, for completeness: not a registered extension.
    let error = search_extension("broken-one".into(), "q".into(), 1)
        .await
        .unwrap_err();
    assert_eq!(error.kind, ErrorKind::NotFound);
}
