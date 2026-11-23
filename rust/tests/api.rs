//! The API as Dart will use it: one shared, initialized extension system.
//! Every test uses its own extension ids, so they do not interfere.

mod common;

use std::collections::HashMap;

use common::{init, manifest, package, zip_of};
use rust_lib_kyounime::api::extensions::*;
use rust_lib_kyounime::api::types::*;

fn kind<T: std::fmt::Debug>(result: Result<T, ExtensionError>) -> (ErrorKind, ExtensionError) {
    let error = result.expect_err("expected an error");
    (error.kind, error)
}

#[tokio::test]
async fn initialization_is_idempotent() {
    let root = init(300);

    // A second call (hot restart, say) is ignored, even with another path.
    let elsewhere = root.parent().unwrap().join("must-not-be-created");
    init_extensions(elsewhere.display().to_string()).unwrap();

    assert!(!elsewhere.exists());
    assert!(root.is_dir());
}

#[tokio::test]
async fn installing_describes_the_extension() {
    init(300);

    let package = zip_of(&[
        (
            "manifest.json",
            &manifest(
                "api-info",
                "1.0.0",
                "manga",
                r#"["search","ongoing","episodes"]"#,
                r#"["https://Example.com:443"]"#,
            ),
        ),
        (
            "index.js",
            "export default { search() {}, ongoing() {}, episodes() {} };",
        ),
    ]);

    let installed = install_extension(package.clone()).await.unwrap();

    assert_eq!(installed.previous_version, None);
    assert_eq!(installed.extension.id, "api-info");
    assert_eq!(installed.extension.version, "1.0.0");
    assert_eq!(installed.extension.content_kind, ContentKind::Manga);
    assert_eq!(
        installed.extension.allowed_origins,
        ["https://Example.com:443"]
    );

    let mut capabilities = installed.extension.capabilities.clone();
    capabilities.sort_by_key(|c| *c as u8);
    assert_eq!(
        capabilities,
        [
            CapabilityKind::Ongoing,
            CapabilityKind::Search,
            CapabilityKind::Episodes
        ]
    );

    assert_eq!(
        get_extension("api-info".into()).unwrap(),
        Some(installed.extension.clone())
    );
    assert_eq!(get_extension("missing".into()).unwrap(), None);
    assert!(
        list_extensions()
            .unwrap()
            .iter()
            .any(|e| e.id == "api-info")
    );

    let has = |capability, kind| {
        list_extensions_supporting(capability, kind)
            .unwrap()
            .iter()
            .any(|e| e.id == "api-info")
    };

    assert!(has(CapabilityKind::Search, None));
    assert!(has(CapabilityKind::Search, Some(ContentKind::Manga)));
    assert!(!has(CapabilityKind::Search, Some(ContentKind::Anime)));
    assert!(!has(CapabilityKind::Trending, None));

    // Installing again is an update and says what it replaced.
    let again = install_extension(package).await.unwrap();
    assert_eq!(again.previous_version.as_deref(), Some("1.0.0"));
}

#[tokio::test]
async fn results_arrive_in_dart_shaped_types() {
    init(300);

    install_extension(package(
        "api-data",
        r#"["ongoing","search","details","episodes","sources"]"#,
        r#"export default {
            ongoing: ({ page }) => ({
                items: [
                    { id: 7, title: "Seven", cover: "c.jpg", url: "https://x/7" },
                    { id: "b", title: "B", cover: null },
                ],
                has_next: page < 3,
            }),
            search: ({ query }) => ({ items: [{ id: "s", title: query }] }),
            details: ({ id }) => ({
                id, title: "T:" + id, description: "d", status: "Ongoing",
                genres: ["Action", "Drama"],
            }),
            episodes: ({ id }) => [
                { id: 1, title: "Ep 1", number: 1 },
                { id: "e10.5", number: 10.5, date: "2026-01-02" },
            ],
            sources: ({ media_id, episode_id }) => [
                { url: "https://cdn/" + media_id + "/" + episode_id, label: "720p",
                  headers: { referer: "https://x" } },
                { url: "https://cdn/b" },
            ],
        };"#,
    ))
    .await
    .unwrap();

    let summary = |id: &str, title: &str, cover: Option<&str>, url: Option<&str>| ContentSummary {
        id: id.into(),
        title: title.into(),
        cover: cover.map(Into::into),
        url: url.map(Into::into),
    };

    assert_eq!(
        fetch_ongoing("api-data".into(), 2).await.unwrap(),
        ContentPage {
            items: vec![
                summary("7", "Seven", Some("c.jpg"), Some("https://x/7")),
                summary("b", "B", None, None),
            ],
            has_next: true,
        }
    );
    assert!(!fetch_ongoing("api-data".into(), 3).await.unwrap().has_next);

    assert_eq!(
        search_extension("api-data".into(), "naruto".into(), 1)
            .await
            .unwrap(),
        ContentPage {
            items: vec![summary("s", "naruto", None, None)],
            has_next: false,
        }
    );

    assert_eq!(
        fetch_details("api-data".into(), "42".into()).await.unwrap(),
        ContentDetails {
            id: "42".into(),
            title: "T:42".into(),
            cover: None,
            description: Some("d".into()),
            status: Some("Ongoing".into()),
            genres: vec!["Action".into(), "Drama".into()],
            url: None,
        }
    );

    assert_eq!(
        fetch_episodes("api-data".into(), "42".into())
            .await
            .unwrap(),
        vec![
            Episode {
                id: "1".into(),
                title: Some("Ep 1".into()),
                number: Some(1.0),
                date: None
            },
            Episode {
                id: "e10.5".into(),
                title: None,
                number: Some(10.5),
                date: Some("2026-01-02".into())
            },
        ]
    );

    assert_eq!(
        fetch_sources("api-data".into(), "42".into(), "e1".into())
            .await
            .unwrap(),
        vec![
            MediaSource {
                url: "https://cdn/42/e1".into(),
                label: Some("720p".into()),
                headers: HashMap::from([("referer".to_string(), "https://x".to_string())]),
            },
            MediaSource {
                url: "https://cdn/b".into(),
                label: None,
                headers: HashMap::new()
            },
        ]
    );
}

#[tokio::test]
async fn failures_have_a_kind_and_name_the_extension() {
    init(300);

    install_extension(package(
        "api-errors",
        r#"["search","details","episodes"]"#,
        r#"export default {
            search: ({ query }) => {
                if (query === "hang") while (true) {}
                throw new Error("site layout changed");
            },
            details: () => "not an object",
            episodes: () => [],
        };"#,
    ))
    .await
    .unwrap();

    let (k, e) = kind(fetch_ongoing("no-such".into(), 1).await);
    assert_eq!(
        (k, e.extension_id.as_deref()),
        (ErrorKind::NotFound, Some("no-such"))
    );

    // Declared by nobody: refused without even starting the script.
    let (k, e) = kind(fetch_ongoing("api-errors".into(), 1).await);
    assert_eq!(
        (k, e.extension_id.as_deref()),
        (ErrorKind::Unsupported, Some("api-errors"))
    );

    let (k, e) = kind(search_extension("api-errors".into(), "q".into(), 1).await);
    assert_eq!(
        (k, e.extension_id.as_deref()),
        (ErrorKind::Script, Some("api-errors"))
    );
    assert!(e.message.contains("site layout changed"), "{}", e.message);

    let (k, e) = kind(fetch_details("api-errors".into(), "1".into()).await);
    assert_eq!(
        (k, e.extension_id.as_deref()),
        (ErrorKind::InvalidResult, Some("api-errors"))
    );

    // The config used by these tests allows 1 second per call.
    let started = std::time::Instant::now();
    let (k, e) = kind(search_extension("api-errors".into(), "hang".into(), 1).await);
    assert_eq!(
        (k, e.extension_id.as_deref()),
        (ErrorKind::Timeout, Some("api-errors"))
    );
    assert!(started.elapsed() < std::time::Duration::from_secs(5));

    // ...and a timed-out extension recovers on the next call.
    let (k, _) = kind(search_extension("api-errors".into(), "q".into(), 1).await);
    assert_eq!(k, ErrorKind::Script);
    assert_eq!(
        fetch_episodes("api-errors".into(), "1".into())
            .await
            .unwrap(),
        vec![]
    );

    // Messages are usable as they are.
    assert_eq!(e.to_string(), e.message);
}

#[tokio::test]
async fn bad_packages_are_rejected_with_the_right_kind() {
    init(300);

    let (k, _) = kind(install_extension(b"definitely not a zip".to_vec()).await);
    assert_eq!(k, ErrorKind::InvalidPackage);

    let bad_manifest = zip_of(&[
        (
            "manifest.json",
            &manifest("../escape", "1.0.0", "anime", r#"["search"]"#, "[]"),
        ),
        ("index.js", "export default { search() {} };"),
    ]);
    let (k, _) = kind(install_extension(bad_manifest).await);
    assert_eq!(k, ErrorKind::InvalidManifest);

    let lies = package(
        "api-liar",
        r#"["search","details"]"#,
        "export default { search() {} };",
    );
    let (k, e) = kind(install_extension(lies).await);
    assert_eq!(k, ErrorKind::MissingExport);
    assert!(e.message.contains("details"), "{}", e.message);

    let broken = package("api-broken", r#"["search"]"#, "export default {{{");
    let (k, _) = kind(install_extension(broken).await);
    assert_eq!(k, ErrorKind::Script);

    assert!(get_extension("api-liar".into()).unwrap().is_none());
    assert!(get_extension("api-broken".into()).unwrap().is_none());
}

#[tokio::test]
async fn installs_from_a_file_path() {
    init(300);

    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("ext.zip");
    std::fs::write(
        &path,
        package(
            "api-file",
            r#"["search"]"#,
            "export default { search() {} };",
        ),
    )
    .unwrap();

    let installed = install_extension_from_file(path.display().to_string())
        .await
        .unwrap();
    assert_eq!(installed.extension.id, "api-file");

    let (k, _) = kind(
        install_extension_from_file(dir.path().join("missing.zip").display().to_string()).await,
    );
    assert_eq!(k, ErrorKind::Io);

    // An oversized file is refused before it is read into memory.
    let huge = dir.path().join("huge.zip");
    std::fs::File::create(&huge)
        .unwrap()
        .set_len(17 * 1024 * 1024)
        .unwrap();
    let (k, _) = kind(install_extension_from_file(huge.display().to_string()).await);
    assert_eq!(k, ErrorKind::InvalidPackage);
}

#[tokio::test]
async fn uninstalling_removes_the_extension() {
    init(300);

    install_extension(package(
        "api-gone",
        r#"["search"]"#,
        "export default { search() {} };",
    ))
    .await
    .unwrap();
    assert!(get_extension("api-gone".into()).unwrap().is_some());

    uninstall_extension("api-gone".into()).await.unwrap();

    assert!(get_extension("api-gone".into()).unwrap().is_none());
    assert!(
        !list_extensions()
            .unwrap()
            .iter()
            .any(|e| e.id == "api-gone")
    );

    let (k, e) = kind(uninstall_extension("api-gone".into()).await);
    assert_eq!(
        (k, e.extension_id.as_deref()),
        (ErrorKind::NotFound, Some("api-gone"))
    );
}
