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
                r#"["search","ongoing","details"]"#,
                r#"["https://Example.com:443"]"#,
            ),
        ),
        (
            "index.js",
            "export default { search() {}, ongoing() {}, details() {} };",
        ),
    ]);

    let installed = install_extension(package.clone()).await.unwrap();

    assert_eq!(installed.previous_version, None);
    assert_eq!(installed.extension.id, "api-info");
    assert_eq!(installed.extension.version, "1.0.0");
    assert_eq!(installed.extension.content_kinds, vec![ContentKind::Manga]);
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
            CapabilityKind::Details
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

    assert!(has(CapabilityKind::Search, &[]));
    assert!(has(CapabilityKind::Search, &[ContentKind::Manga]));
    assert!(!has(CapabilityKind::Search, &[ContentKind::Anime]));
    assert!(!has(CapabilityKind::Trending, &[]));

    // Installing again is an update and says what it replaced.
    let again = install_extension(package).await.unwrap();
    assert_eq!(again.previous_version.as_deref(), Some("1.0.0"));
}

#[tokio::test]
async fn genre_capabilities_are_optional_and_exposed_to_dart() {
    init(300);

    install_extension(package(
        "api-genres",
        r#"["genres","genre_search"]"#,
        r#"export default {
            genres: ({ content_kind }) => [
                { id: content_kind === "anime" ? 7 : 8, name: "Action" },
                { id: "slice-of-life", name: "Slice of Life" }
            ],
            genre_search: ({ genre_id, content_kind, page }) => ({
                items: [{ id: content_kind + "-" + genre_id + "-" + page, title: "Result" }],
                has_next: page < 2
            })
        };"#,
    ))
    .await
    .unwrap();

    let extension = get_extension("api-genres".into()).unwrap().unwrap();
    assert!(extension.capabilities.contains(&CapabilityKind::Genres));
    assert!(
        extension
            .capabilities
            .contains(&CapabilityKind::GenreSearch)
    );

    let genres = fetch_genres("api-genres".into(), ContentKind::Anime)
        .await
        .unwrap();
    assert_eq!(
        genres,
        vec![
            Genre {
                id: "7".into(),
                name: "Action".into()
            },
            Genre {
                id: "slice-of-life".into(),
                name: "Slice of Life".into()
            },
        ]
    );

    let page = search_by_genre("api-genres".into(), "7".into(), ContentKind::Anime, 2)
        .await
        .unwrap();
    assert_eq!(page.items[0].id, "anime-7-2");
    assert!(!page.has_next);

    let (k, _) = kind(fetch_genres("api-genres".into(), ContentKind::Manga).await);
    assert_eq!(k, ErrorKind::Unsupported);
    let (k, _) =
        kind(search_by_genre("api-genres".into(), "7".into(), ContentKind::Manga, 1).await);
    assert_eq!(k, ErrorKind::Unsupported);

    install_extension(package(
        "api-no-genres",
        r#"["search"]"#,
        "export default { search() { return { items: [] }; } };",
    ))
    .await
    .unwrap();
    let (k, error) = kind(fetch_genres("api-no-genres".into(), ContentKind::Anime).await);
    assert_eq!(k, ErrorKind::Unsupported);
    assert_eq!(error.extension_id.as_deref(), Some("api-no-genres"));
    let (k, _) =
        kind(search_by_genre("api-no-genres".into(), "7".into(), ContentKind::Anime, 1).await);
    assert_eq!(k, ErrorKind::Unsupported);

    // Genre listing and genre search are independently optional.
    install_extension(package(
        "api-genres-only",
        r#"[ "genres" ]"#,
        r#"export default {
            genres: ({ content_kind }) => [
                { id: content_kind === "anime" ? 21 : 22, name: "Drama" }
            ]
        };"#,
    ))
    .await
    .unwrap();

    let genres = fetch_genres("api-genres-only".into(), ContentKind::Anime)
        .await
        .unwrap();
    assert_eq!(
        genres,
        vec![Genre {
            id: "21".into(),
            name: "Drama".into()
        }]
    );
    let (k, _) = kind(
        search_by_genre(
            "api-genres-only".into(),
            "21".into(),
            ContentKind::Anime,
            1,
        )
        .await,
    );
    assert_eq!(k, ErrorKind::Unsupported);

    install_extension(package(
        "api-genre-search-only",
        r#"[ "genre_search" ]"#,
        r#"export default {
            genre_search: ({ genre_id, content_kind, page }) => ({
                items: [{
                    id: content_kind + "-" + genre_id + "-" + page,
                    title: "Genre-only result"
                }],
                has_next: false
            })
        };"#,
    ))
    .await
    .unwrap();

    let (k, _) = kind(
        fetch_genres("api-genre-search-only".into(), ContentKind::Anime).await,
    );
    assert_eq!(k, ErrorKind::Unsupported);
    let page = search_by_genre(
        "api-genre-search-only".into(),
        "action".into(),
        ContentKind::Anime,
        1,
    )
    .await
    .unwrap();
    assert_eq!(page.items[0].id, "anime-action-1");
    assert_eq!(page.items[0].title, "Genre-only result");

    install_extension(package(
        "api-genre-errors",
        r#"[ "genres", "genre_search" ]"#,
        r#"export default {
            genres: () => { throw new Error("genre endpoint changed"); },
            genre_search: () => ({ items: "not an array" })
        };"#,
    ))
    .await
    .unwrap();

    let (k, error) = kind(fetch_genres("api-genre-errors".into(), ContentKind::Anime).await);
    assert_eq!(k, ErrorKind::Script);
    assert!(error.message.contains("genre endpoint changed"));

    let (k, _) = kind(
        search_by_genre(
            "api-genre-errors".into(),
            "action".into(),
            ContentKind::Anime,
            1,
        )
        .await,
    );
    assert_eq!(k, ErrorKind::InvalidResult);
}

#[tokio::test]
async fn results_arrive_in_dart_shaped_types() {
    init(300);

    install_extension(package(
        "api-data",
        r#"["ongoing","search","details","media"]"#,
        r#"export default {
            ongoing: ({ page }) => ({
                items: [
                    { id: 7, title: "Seven", poster: "p.jpg", banner: "b.jpg", cover: "c.jpg", url: "https://x/7" },
                    { id: "b", title: "B", cover: null },
                ],
                has_next: page < 3,
            }),
            search: ({ query }) => ({ items: [{ id: "s", title: query }] }),
            details: ({ id }) => ({
                id, title: "T:" + id, poster: "detail-poster.jpg", banner: "detail-banner.jpg",
                description: "d", status: "Ongoing", genres: ["Action", "Drama"],
                episodes: [
                    { id: 1, title: "Ep 1", number: 1 },
                    { id: "e10.5", number: 10.5, date: "2026-01-02" },
                ],
            }),
            media: ({ content_id, episode_id }) => [
                { url: "https://cdn/" + content_id + "/" + episode_id, label: "720p",
                  headers: { referer: "https://x" } },
                { url: "https://cdn/b" },
            ],
        };"#,
    ))
    .await
    .unwrap();

    let summary = |id: &str,
                   title: &str,
                   poster: Option<&str>,
                   banner: Option<&str>,
                   cover: Option<&str>,
                   url: Option<&str>| ContentSummary {
        id: id.into(),
        title: title.into(),
        poster: poster.map(Into::into),
        banner: banner.map(Into::into),
        cover: cover.map(Into::into),
        url: url.map(Into::into),
    };

    let first_page = fetch_ongoing("api-data".into(), 2).await.unwrap();
    assert_eq!(first_page.items[0].poster.as_deref(), Some("p.jpg"));
    assert_eq!(first_page.items[0].banner.as_deref(), Some("b.jpg"));
    assert_eq!(first_page.items[0].cover.as_deref(), Some("c.jpg"));
    assert_eq!(
        first_page,
        ContentPage {
            items: vec![
                summary(
                    "7",
                    "Seven",
                    Some("p.jpg"),
                    Some("b.jpg"),
                    Some("c.jpg"),
                    Some("https://x/7"),
                ),
                summary("b", "B", None, None, None, None),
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
            items: vec![summary("s", "naruto", None, None, None, None)],
            has_next: false,
        }
    );

    let details = fetch_details("api-data".into(), "42".into()).await.unwrap();
    assert_eq!(details.poster.as_deref(), Some("detail-poster.jpg"));
    assert_eq!(details.banner.as_deref(), Some("detail-banner.jpg"));
    assert_eq!(
        details,
        ContentDetails {
            id: "42".into(),
            title: "T:42".into(),
            poster: Some("detail-poster.jpg".into()),
            banner: Some("detail-banner.jpg".into()),
            cover: None,
            description: Some("d".into()),
            status: Some("Ongoing".into()),
            genres: vec!["Action".into(), "Drama".into()],
            url: None,
            episodes: vec![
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
            ],
        }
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
                format: None,
            },
            MediaSource {
                url: "https://cdn/b".into(),
                label: None,
                headers: HashMap::new(),
                format: None,
            },
        ]
    );
}

#[tokio::test]
async fn failures_have_a_kind_and_name_the_extension() {
    init(300);

    install_extension(package(
        "api-errors",
        r#"["search","details"]"#,
        r#"export default {
            search: ({ query }) => {
                if (query === "hang") while (true) {}
                throw new Error("site layout changed");
            },
            details: () => "not an object",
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
