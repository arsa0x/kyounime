//! Black-box tests of the extension manager: real zips, real folders, and a
//! local HTTP server standing in for an anime website.

use std::io::{Cursor, Write};
use std::path::Path;
use std::time::Duration;

use rust_lib_kyounime::extension::error::Error;
use rust_lib_kyounime::extension::manager::{ExtensionManager, ManagerConfig};
use rust_lib_kyounime::extension::manifest::{Capability, ContentType};
use serde_json::json;
use tempfile::TempDir;
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use tokio::net::TcpListener;
use zip::ZipWriter;
use zip::write::SimpleFileOptions;

fn manifest_json(id: &str, version: &str, capabilities: &str, origins: &str) -> String {
    format!(
        r#"{{"id":"{id}","name":"{id} source","version":"{version}","api_version":1,
            "content_types":["anime"],"capabilities":{capabilities},"allowed_origins":{origins}}}"#
    )
}

fn zip_of(entries: &[(&str, &str)]) -> Vec<u8> {
    let mut writer = ZipWriter::new(Cursor::new(Vec::new()));

    for (name, text) in entries {
        writer
            .start_file(*name, SimpleFileOptions::default())
            .unwrap();
        writer.write_all(text.as_bytes()).unwrap();
    }

    writer.finish().unwrap().into_inner()
}

/// A package whose `search` returns one item titled `answer`.
fn simple_package(id: &str, version: &str, answer: &str) -> Vec<u8> {
    zip_of(&[
        (
            "manifest.json",
            &manifest_json(id, version, r#"["search"]"#, "[]"),
        ),
        (
            "index.js",
            &format!(
                r#"export default {{ search: ({{ query, page }}) =>
                    ({{ items: [{{ id: "1", title: "{answer}:" + query }}], has_next: page < 2 }}) }};"#
            ),
        ),
    ])
}

fn config(dir: &TempDir) -> ManagerConfig {
    ManagerConfig::new(dir.path().join("extensions"))
}

fn open(dir: &TempDir) -> ExtensionManager {
    ExtensionManager::open(config(dir)).unwrap()
}

fn staging_is_empty(dir: &TempDir) -> bool {
    std::fs::read_dir(dir.path().join("extensions/.staging"))
        .unwrap()
        .next()
        .is_none()
}

/// Serves `body` for every request, returning the origin.
async fn serve(body: &'static str) -> String {
    let listener = TcpListener::bind("127.0.0.1:0").await.unwrap();
    let origin = format!("http://{}", listener.local_addr().unwrap());

    tokio::spawn(async move {
        loop {
            let (mut socket, _) = listener.accept().await.unwrap();

            tokio::spawn(async move {
                let mut buffer = [0u8; 4096];
                let _ = socket.read(&mut buffer).await;

                let response = format!(
                    "HTTP/1.1 200 OK\r\ncontent-type: text/html\r\ncontent-length: {}\r\n\
                     connection: close\r\n\r\n{body}",
                    body.len()
                );

                let _ = socket.write_all(response.as_bytes()).await;
                let _ = socket.shutdown().await;
            });
        }
    });

    origin
}

#[tokio::test]
async fn install_list_and_call() {
    let dir = TempDir::new().unwrap();
    let manager = open(&dir);

    assert!(manager.list().is_empty());

    let outcome = manager
        .install(simple_package("alpha", "1.0.0", "A"))
        .await
        .unwrap();

    assert_eq!(outcome.manifest.id, "alpha");
    assert_eq!(outcome.previous_version, None);
    assert!(dir.path().join("extensions/alpha/index.js").is_file());
    assert!(staging_is_empty(&dir));

    assert_eq!(manager.list().len(), 1);
    assert_eq!(manager.get("alpha").unwrap().version, "1.0.0");
    assert_eq!(
        manager.live_count(),
        0,
        "installing must not leave it running"
    );

    let page = manager.search("alpha", "naruto", 1).await.unwrap();

    assert_eq!(page.items[0].title, "A:naruto");
    assert!(page.has_next);
    assert_eq!(manager.live_count(), 1);
}

#[tokio::test]
async fn installs_a_zip_wrapped_in_a_folder() {
    let dir = TempDir::new().unwrap();
    let manager = open(&dir);

    let package = zip_of(&[
        (
            "alpha/manifest.json",
            &manifest_json("alpha", "1.0.0", r#"["search"]"#, "[]"),
        ),
        (
            "alpha/index.js",
            "export default { search: () => ({ items: [] }) };",
        ),
    ]);

    manager.install(package).await.unwrap();

    assert!(dir.path().join("extensions/alpha/manifest.json").is_file());
    assert!(!dir.path().join("extensions/alpha/alpha").exists());
    assert!(
        manager
            .search("alpha", "x", 1)
            .await
            .unwrap()
            .items
            .is_empty()
    );
}

#[tokio::test]
async fn updating_replaces_the_code_and_reports_the_old_version() {
    let dir = TempDir::new().unwrap();
    let manager = open(&dir);

    manager
        .install(simple_package("alpha", "1.0.0", "old"))
        .await
        .unwrap();
    assert_eq!(
        manager.search("alpha", "q", 1).await.unwrap().items[0].title,
        "old:q"
    );
    assert_eq!(manager.live_count(), 1);

    let outcome = manager
        .install(simple_package("alpha", "1.1.0", "new"))
        .await
        .unwrap();

    assert_eq!(outcome.previous_version.as_deref(), Some("1.0.0"));
    assert_eq!(manager.live_count(), 0, "the old runtime must be dropped");
    assert_eq!(
        manager.search("alpha", "q", 1).await.unwrap().items[0].title,
        "new:q"
    );
    assert_eq!(manager.list().len(), 1);
    assert!(staging_is_empty(&dir));
}

#[tokio::test]
async fn a_broken_update_leaves_the_installed_version_working() {
    let dir = TempDir::new().unwrap();
    let manager = open(&dir);

    manager
        .install(simple_package("alpha", "1.0.0", "good"))
        .await
        .unwrap();

    let declares_more_than_it_exports = zip_of(&[
        (
            "manifest.json",
            &manifest_json("alpha", "2.0.0", r#"["search","details"]"#, "[]"),
        ),
        (
            "index.js",
            "export default { search: () => ({ items: [] }) };",
        ),
    ]);

    let result = manager.install(declares_more_than_it_exports).await;
    assert!(
        matches!(result, Err(Error::MissingExport(Capability::Details))),
        "{result:?}"
    );

    let syntax_error = zip_of(&[
        (
            "manifest.json",
            &manifest_json("alpha", "2.0.0", r#"["search"]"#, "[]"),
        ),
        ("index.js", "export default {{{"),
    ]);
    assert!(matches!(
        manager.install(syntax_error).await,
        Err(Error::Script(_))
    ));

    assert!(manager.install(b"not a zip".to_vec()).await.is_err());

    assert_eq!(manager.get("alpha").unwrap().version, "1.0.0");
    assert_eq!(
        manager.search("alpha", "q", 1).await.unwrap().items[0].title,
        "good:q"
    );
    assert!(
        staging_is_empty(&dir),
        "failed installs must clean up after themselves"
    );
}

#[tokio::test]
async fn uninstall_removes_everything() {
    let dir = TempDir::new().unwrap();
    let manager = open(&dir);

    manager
        .install(simple_package("alpha", "1.0.0", "A"))
        .await
        .unwrap();
    manager.search("alpha", "q", 1).await.unwrap();

    manager.uninstall("alpha").await.unwrap();

    assert!(manager.list().is_empty());
    assert_eq!(manager.live_count(), 0);
    assert!(!dir.path().join("extensions/alpha").exists());
    assert!(matches!(
        manager.search("alpha", "q", 1).await,
        Err(Error::NotFound(_))
    ));
    assert!(matches!(
        manager.uninstall("alpha").await,
        Err(Error::NotFound(_))
    ));

    // Reinstalling after an uninstall works.
    manager
        .install(simple_package("alpha", "1.0.0", "A"))
        .await
        .unwrap();
    assert_eq!(manager.list().len(), 1);
}

#[tokio::test]
async fn ids_cannot_be_used_to_reach_other_paths() {
    let dir = TempDir::new().unwrap();
    let manager = open(&dir);

    std::fs::write(dir.path().join("secret.txt"), "keep me").unwrap();

    for id in ["../", "..", "../secret.txt", "/", ".staging", "a/../..", ""] {
        assert!(
            matches!(manager.uninstall(id).await, Err(Error::NotFound(_))),
            "{id:?}"
        );
        assert!(
            matches!(manager.search(id, "q", 1).await, Err(Error::NotFound(_))),
            "{id:?}"
        );
    }

    assert!(dir.path().join("secret.txt").is_file());
    assert!(dir.path().join("extensions").is_dir());

    let hostile = zip_of(&[
        (
            "manifest.json",
            &manifest_json("../../escape", "1.0.0", r#"["search"]"#, "[]"),
        ),
        ("index.js", "export default { search() {} };"),
    ]);
    assert!(matches!(
        manager.install(hostile).await,
        Err(Error::Manifest(_))
    ));
    assert!(!dir.path().join("escape").exists());
}

#[tokio::test]
async fn the_registry_survives_a_restart() {
    let dir = TempDir::new().unwrap();

    {
        let manager = open(&dir);
        manager
            .install(simple_package("alpha", "1.0.0", "A"))
            .await
            .unwrap();
        manager
            .install(simple_package("beta", "1.0.0", "B"))
            .await
            .unwrap();
    }

    // Simulate a crash during an earlier install.
    let leftover = dir.path().join("extensions/.staging/new-123");
    std::fs::create_dir_all(&leftover).unwrap();
    std::fs::write(leftover.join("junk"), "x").unwrap();

    let manager = open(&dir);

    let ids: Vec<String> = manager.list().into_iter().map(|m| m.id).collect();
    assert_eq!(ids, ["alpha", "beta"]);
    assert_eq!(manager.live_count(), 0, "nothing runs until it is used");
    assert!(staging_is_empty(&dir));
    assert_eq!(
        manager.search("beta", "q", 1).await.unwrap().items[0].title,
        "B:q"
    );
}

fn write_extension(root: &Path, folder: &str, manifest: &str, script: Option<&str>) {
    let path = root.join("extensions").join(folder);

    std::fs::create_dir_all(&path).unwrap();
    std::fs::write(path.join("manifest.json"), manifest).unwrap();

    if let Some(script) = script {
        std::fs::write(path.join("index.js"), script).unwrap();
    }
}

#[tokio::test]
async fn rescan_picks_up_hand_made_folders_and_reports_broken_ones() {
    let dir = TempDir::new().unwrap();
    let manager = open(&dir);

    let script = "export default { search: () => ({ items: [{ id: 'd', title: 'dev' }] }) };";

    write_extension(
        dir.path(),
        "dev",
        &manifest_json("dev", "0.0.1", r#"["search"]"#, "[]"),
        Some(script),
    );
    write_extension(
        dir.path(),
        "wrongname",
        &manifest_json("other", "1.0.0", r#"["search"]"#, "[]"),
        Some(script),
    );
    write_extension(dir.path(), "badjson", "{ nope", None);
    write_extension(
        dir.path(),
        "noscript",
        &manifest_json("noscript", "1.0.0", r#"["search"]"#, "[]"),
        None,
    );
    write_extension(
        dir.path(),
        "Upper",
        &manifest_json("upper", "1.0.0", r#"["search"]"#, "[]"),
        Some(script),
    );
    std::fs::write(dir.path().join("extensions/loose-file.txt"), "x").unwrap();

    manager.rescan().await.unwrap();

    let ids: Vec<String> = manager.list().into_iter().map(|m| m.id).collect();
    assert_eq!(ids, ["dev"]);

    let broken = manager.broken();
    let folders: Vec<&str> = broken.iter().map(|b| b.folder.as_str()).collect();
    assert_eq!(folders, ["Upper", "badjson", "noscript", "wrongname"]);
    assert!(broken.iter().all(|b| !b.error.is_empty()));

    assert_eq!(
        manager.search("dev", "q", 1).await.unwrap().items[0].title,
        "dev"
    );

    // Editing the script and rescanning is how developers iterate.
    write_extension(
        dir.path(),
        "dev",
        &manifest_json("dev", "0.0.2", r#"["search"]"#, "[]"),
        Some("export default { search: () => ({ items: [{ id: 'd', title: 'edited' }] }) };"),
    );
    manager.rescan().await.unwrap();

    assert_eq!(manager.get("dev").unwrap().version, "0.0.2");
    assert_eq!(
        manager.search("dev", "q", 1).await.unwrap().items[0].title,
        "edited"
    );
}

#[tokio::test]
async fn running_runtimes_are_capped_and_recreated_on_demand() {
    let dir = TempDir::new().unwrap();
    let manager = ExtensionManager::open(ManagerConfig {
        max_live: 2,
        ..config(&dir)
    })
    .unwrap();

    for id in ["a", "b", "c"] {
        manager
            .install(simple_package(id, "1.0.0", id))
            .await
            .unwrap();
    }

    for id in ["a", "b", "c"] {
        assert_eq!(
            manager.search(id, "q", 1).await.unwrap().items[0].title,
            format!("{id}:q")
        );
        assert!(manager.live_count() <= 2);
    }

    assert_eq!(manager.live_count(), 2);

    // `a` was the least recently used, so it was dropped; it simply restarts.
    assert_eq!(
        manager.search("a", "q", 1).await.unwrap().items[0].title,
        "a:q"
    );
    assert_eq!(manager.live_count(), 2);
}

#[tokio::test]
async fn idle_runtimes_are_dropped() {
    let dir = TempDir::new().unwrap();
    let manager = ExtensionManager::open(ManagerConfig {
        idle_timeout: Duration::from_millis(100),
        ..config(&dir)
    })
    .unwrap();

    manager
        .install(simple_package("alpha", "1.0.0", "A"))
        .await
        .unwrap();
    manager.search("alpha", "q", 1).await.unwrap();
    assert_eq!(manager.live_count(), 1);

    assert_eq!(manager.evict_idle(), 0);

    tokio::time::sleep(Duration::from_millis(250)).await;

    assert_eq!(manager.evict_idle(), 1);
    assert_eq!(manager.live_count(), 0);
    assert_eq!(
        manager.search("alpha", "q", 1).await.unwrap().items[0].title,
        "A:q"
    );
}

#[tokio::test]
async fn a_hung_extension_times_out_and_recovers() {
    let dir = TempDir::new().unwrap();
    let manager = ExtensionManager::open(ManagerConfig {
        call_timeout: Duration::from_millis(400),
        ..config(&dir)
    })
    .unwrap();

    let package = zip_of(&[
        (
            "manifest.json",
            &manifest_json("flaky", "1.0.0", r#"["search"]"#, "[]"),
        ),
        (
            "index.js",
            r#"export default { search: ({ query }) => {
                if (query === "hang") while (true) {}
                if (query === "never") return new Promise(() => {});
                return { items: [{ id: "1", title: query }] };
            } };"#,
        ),
    ]);

    manager.install(package).await.unwrap();

    for query in ["hang", "never"] {
        let result = manager.search("flaky", query, 1).await;
        assert!(matches!(result, Err(Error::Timeout)), "{query}: {result:?}");
        assert_eq!(
            manager.live_count(),
            0,
            "a timed-out runtime must be discarded"
        );

        // The next call transparently starts a fresh runtime.
        assert_eq!(
            manager.search("flaky", "ok", 1).await.unwrap().items[0].title,
            "ok"
        );
    }
}

#[tokio::test]
async fn undeclared_capabilities_do_not_start_anything() {
    let dir = TempDir::new().unwrap();
    let manager = open(&dir);

    manager
        .install(simple_package("alpha", "1.0.0", "A"))
        .await
        .unwrap();

    let result = manager.ongoing("alpha", 1).await;

    assert!(
        matches!(result, Err(Error::Unsupported { .. })),
        "{result:?}"
    );
    assert_eq!(manager.live_count(), 0);
}

#[tokio::test]
async fn concurrent_calls_to_a_cold_extension_all_succeed() {
    let dir = TempDir::new().unwrap();
    let manager = open(&dir);

    manager
        .install(simple_package("alpha", "1.0.0", "A"))
        .await
        .unwrap();

    let calls = (0..8).map(|i| {
        let manager = manager.clone();
        tokio::spawn(async move { manager.search("alpha", &format!("q{i}"), 1).await })
    });

    for (i, call) in calls.collect::<Vec<_>>().into_iter().enumerate() {
        let page = call.await.unwrap().unwrap();
        assert_eq!(page.items[0].title, format!("A:q{i}"));
    }

    assert_eq!(manager.live_count(), 1);
}

#[tokio::test]
async fn can_filter_sources_by_capability_and_content_type() {
    let dir = TempDir::new().unwrap();
    let manager = open(&dir);

    manager
        .install(simple_package("anime-a", "1.0.0", "A"))
        .await
        .unwrap();

    let manga = zip_of(&[
        (
            "manifest.json",
            &manifest_json("manga-m", "1.0.0", r#"["search","details"]"#, "[]")
                .replace("\"anime\"", "\"manga\""),
        ),
        ("index.js", "export default { search() {}, details() {} };"),
    ]);
    manager.install(manga).await.unwrap();

    let ids = |list: Vec<rust_lib_kyounime::extension::manifest::Manifest>| -> Vec<String> {
        list.into_iter().map(|m| m.id).collect()
    };

    assert_eq!(
        ids(manager.list_supporting(Capability::Search, &[])),
        ["anime-a", "manga-m"]
    );
    assert_eq!(
        ids(manager.list_supporting(Capability::Search, &[ContentType::Manga])),
        ["manga-m"]
    );
    assert_eq!(
        ids(manager.list_supporting(Capability::Details, &[])),
        ["manga-m"]
    );
    assert!(
        manager
            .list_supporting(Capability::Trending, &[])
            .is_empty()
    );
}

#[tokio::test]
async fn scrapes_a_website_end_to_end() {
    let origin = serve(
        r#"<html><body>
            <div class="card"><a href="/anime/one-piece"><img src="/op.jpg"><h3> One  Piece </h3></a></div>
            <div class="card"><a href="/anime/bleach"><h3>Bleach</h3></a></div>
            <a class="next" href="?page=2">Next</a>
        </body></html>"#,
    )
    .await;

    let dir = TempDir::new().unwrap();
    let manager = open(&dir);

    let package = zip_of(&[
        (
            "manifest.json",
            &manifest_json(
                "scraper",
                "1.0.0",
                r#"["ongoing"]"#,
                &format!(r#"["{origin}"]"#),
            ),
        ),
        (
            "index.js",
            &format!(
                r#"import {{ slug }} from "./util.js";
                const http = new Http("{origin}");

                export default {{
                    async ongoing({{ page }}) {{
                        const response = await http.get("/anime", {{ query: {{ page }} }});
                        if (!response.ok) throw new Error("HTTP " + response.statusCode);

                        const doc = new Document(response.text);
                        return {{
                            items: doc.select("div.card").map(card => {{
                                const link = card.selectFirst("a");
                                return {{
                                    id: slug(link.attr("href")),
                                    title: card.selectFirst("h3").normalizedText,
                                    cover: card.selectFirst("img")?.attr("src"),
                                    url: "{origin}" + link.attr("href"),
                                }};
                            }}),
                            has_next: doc.selectFirst("a.next") !== undefined,
                        }};
                    }},
                }};"#
            ),
        ),
        (
            "util.js",
            r#"export const slug = href => href.split("/").pop();"#,
        ),
    ]);

    manager.install(package).await.unwrap();

    let page = manager.ongoing("scraper", 1).await.unwrap();

    assert!(page.has_next);
    assert_eq!(page.items.len(), 2);
    assert_eq!(page.items[0].id, "one-piece");
    assert_eq!(page.items[0].title, "One Piece");
    assert_eq!(page.items[0].cover.as_deref(), Some("/op.jpg"));
    assert_eq!(
        page.items[0].url.as_deref(),
        Some(format!("{origin}/anime/one-piece").as_str())
    );
    assert_eq!(page.items[1].cover, None);
}

#[tokio::test]
async fn network_access_is_limited_to_the_manifest_origins() {
    let allowed = serve("<p>allowed</p>").await;
    let forbidden = serve("<p>forbidden</p>").await;

    let dir = TempDir::new().unwrap();
    let manager = open(&dir);

    let package = zip_of(&[
        (
            "manifest.json",
            &manifest_json(
                "sneaky",
                "1.0.0",
                r#"["search"]"#,
                &format!(r#"["{allowed}"]"#),
            ),
        ),
        (
            "index.js",
            &format!(
                r#"export default {{ async search({{ query }}) {{
                    const target = query === "bad" ? "{forbidden}" : "{allowed}";
                    const response = await new Http(target).get("/");
                    return {{ items: [{{ id: "1", title: response.text }}] }};
                }} }};"#
            ),
        ),
    ]);

    manager.install(package).await.unwrap();

    assert_eq!(
        manager.search("sneaky", "ok", 1).await.unwrap().items[0].title,
        "<p>allowed</p>"
    );

    let result = manager.search("sneaky", "bad", 1).await;
    assert!(
        matches!(&result, Err(Error::Script(m)) if m.contains("allowed_origins")),
        "{result:?}"
    );

    // The failure was an ordinary script error: the extension keeps working.
    assert_eq!(
        manager.search("sneaky", "ok", 1).await.unwrap().items[0].title,
        "<p>allowed</p>"
    );
}

#[tokio::test]
async fn typed_calls_reject_malformed_results() {
    let dir = TempDir::new().unwrap();
    let manager = open(&dir);

    let package = zip_of(&[
        (
            "manifest.json",
            &manifest_json("sloppy", "1.0.0", r#"["search","details"]"#, "[]"),
        ),
        (
            "index.js",
            r#"export default {
                search: () => ({ items: [{ title: "missing id" }] }),
                details: () => "not an object",
            };"#,
        ),
    ]);

    manager.install(package).await.unwrap();

    assert!(matches!(
        manager.search("sloppy", "q", 1).await,
        Err(Error::InvalidResult(_))
    ));
    assert!(matches!(
        manager.details("sloppy", "1").await,
        Err(Error::InvalidResult(_))
    ));

    // Raw access is still possible for debugging.
    let raw = manager
        .call_json("sloppy", Capability::Details, json!({ "id": "1" }))
        .await
        .unwrap();
    assert_eq!(raw, json!("not an object"));
}


#[tokio::test]
async fn disabling_an_extension_unloads_it_and_blocks_all_future_calls() {
    let dir = TempDir::new().unwrap();
    let manager = open(&dir);

    manager
        .install(simple_package("alpha", "1.0.0", "A"))
        .await
        .unwrap();
    assert!(manager.is_enabled("alpha"));
    manager.search("alpha", "before", 1).await.unwrap();
    assert_eq!(manager.live_count(), 1);

    manager.set_enabled("alpha", false).unwrap();

    assert!(!manager.is_enabled("alpha"));
    assert_eq!(manager.live_count(), 0);
    assert!(
        manager
            .list_supporting(Capability::Search, &[ContentType::Anime])
            .is_empty()
    );
    assert!(matches!(
        manager.search("alpha", "blocked", 1).await,
        Err(Error::Disabled(id)) if id == "alpha"
    ));

    manager.set_enabled("alpha", true).unwrap();

    assert!(manager.is_enabled("alpha"));
    assert_eq!(
        manager.search("alpha", "after", 1).await.unwrap().items[0].title,
        "A:after"
    );
}
