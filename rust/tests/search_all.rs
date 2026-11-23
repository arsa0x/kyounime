//! Tests of `ExtensionManager::search_all` (search across every source).

use std::io::{Cursor, Write};
use std::sync::Arc;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::time::{Duration, Instant};

use rust_lib_kyounime::extension::error::Error;
use rust_lib_kyounime::extension::manager::{ExtensionManager, ManagerConfig, SearchAllOptions};
use rust_lib_kyounime::extension::manifest::ContentType;
use tempfile::TempDir;
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use tokio::net::TcpListener;
use zip::ZipWriter;
use zip::write::SimpleFileOptions;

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

fn package(id: &str, content_type: &str, origins: &str, script: &str) -> Vec<u8> {
    zip_of(&[
        (
            "manifest.json",
            &format!(
                r#"{{"id":"{id}","name":"{id}","version":"1.0.0","api_version":1,
                    "content_type":"{content_type}","capabilities":["search"],
                    "allowed_origins":{origins}}}"#
            ),
        ),
        ("index.js", script),
    ])
}

/// A source that answers immediately without touching the network.
fn instant(id: &str, content_type: &str) -> Vec<u8> {
    package(
        id,
        content_type,
        "[]",
        &format!(
            r#"export default {{ search: ({{ query }}) =>
                ({{ items: [{{ id: "{id}", title: "{id}:" + query }}] }}) }};"#
        ),
    )
}

struct Server {
    origin: String,
    in_flight: Arc<AtomicUsize>,
    max_in_flight: Arc<AtomicUsize>,
}

/// A website that takes `delay` to answer and records how many requests it
/// served at the same time.
async fn slow_server(delay: Duration) -> Server {
    let listener = TcpListener::bind("127.0.0.1:0").await.unwrap();
    let origin = format!("http://{}", listener.local_addr().unwrap());
    let in_flight = Arc::new(AtomicUsize::new(0));
    let max_in_flight = Arc::new(AtomicUsize::new(0));

    let (current, maximum) = (in_flight.clone(), max_in_flight.clone());

    tokio::spawn(async move {
        loop {
            let (mut socket, _) = listener.accept().await.unwrap();
            let (current, maximum) = (current.clone(), maximum.clone());

            tokio::spawn(async move {
                let now = current.fetch_add(1, Ordering::SeqCst) + 1;
                maximum.fetch_max(now, Ordering::SeqCst);

                let mut buffer = [0u8; 4096];
                let _ = socket.read(&mut buffer).await;
                tokio::time::sleep(delay).await;

                let body = "ok";
                let response = format!(
                    "HTTP/1.1 200 OK\r\ncontent-length: {}\r\nconnection: close\r\n\r\n{body}",
                    body.len()
                );
                let _ = socket.write_all(response.as_bytes()).await;
                let _ = socket.shutdown().await;

                current.fetch_sub(1, Ordering::SeqCst);
            });
        }
    });

    Server {
        origin,
        in_flight,
        max_in_flight,
    }
}

fn networked(id: &str, origin: &str) -> Vec<u8> {
    package(
        id,
        "anime",
        &format!(r#"["{origin}"]"#),
        &format!(
            r#"const http = new Http("{origin}");
               export default {{ async search({{ query }}) {{
                   const response = await http.get("/");
                   return {{ items: [{{ id: "{id}", title: "{id}:" + query + ":" + response.text }}] }};
               }} }};"#
        ),
    )
}

fn manager(dir: &TempDir) -> ExtensionManager {
    ExtensionManager::open(ManagerConfig {
        max_live: 16,
        call_timeout: Duration::from_secs(3),
        ..ManagerConfig::new(dir.path().join("extensions"))
    })
    .unwrap()
}

async fn collect(
    manager: &ExtensionManager,
    content_type: Option<ContentType>,
    options: SearchAllOptions,
) -> Vec<rust_lib_kyounime::extension::manager::SourceSearch> {
    let mut answers = Vec::new();

    manager
        .search_all("naruto", 1, content_type, options, |answer| {
            answers.push(answer);
            true
        })
        .await;

    answers
}

#[tokio::test]
async fn every_source_reports_exactly_once_and_failures_stay_local() {
    let dir = TempDir::new().unwrap();
    let manager = manager(&dir);

    manager.install(instant("good-a", "anime")).await.unwrap();
    manager.install(instant("good-b", "anime")).await.unwrap();
    manager
        .install(package(
            "throws",
            "anime",
            "[]",
            r#"export default { search() { throw new Error("site is down"); } };"#,
        ))
        .await
        .unwrap();
    manager
        .install(package(
            "garbage",
            "anime",
            "[]",
            r#"export default { search: () => ({ items: [{}] }) };"#,
        ))
        .await
        .unwrap();

    let mut answers = collect(&manager, None, SearchAllOptions::default()).await;
    answers.sort_by(|a, b| a.extension.id.cmp(&b.extension.id));

    let ids: Vec<&str> = answers.iter().map(|a| a.extension.id.as_str()).collect();
    assert_eq!(ids, ["garbage", "good-a", "good-b", "throws"]);

    assert!(matches!(answers[0].result, Err(Error::InvalidResult(_))));
    assert_eq!(
        answers[1].result.as_ref().unwrap().items[0].title,
        "good-a:naruto"
    );
    assert_eq!(
        answers[2].result.as_ref().unwrap().items[0].title,
        "good-b:naruto"
    );
    assert!(matches!(&answers[3].result, Err(Error::Script(m)) if m.contains("site is down")));
}

#[tokio::test]
async fn concurrency_is_limited() {
    let server = slow_server(Duration::from_millis(250)).await;
    let dir = TempDir::new().unwrap();
    let manager = manager(&dir);

    for i in 0..6 {
        manager
            .install(networked(&format!("net{i}"), &server.origin))
            .await
            .unwrap();
    }

    let options = SearchAllOptions {
        concurrency: 2,
        ..SearchAllOptions::default()
    };
    let started = Instant::now();
    let answers = collect(&manager, None, options).await;

    assert_eq!(answers.len(), 6);
    assert!(answers.iter().all(|a| a.result.is_ok()), "{answers:?}");
    assert_eq!(
        server.max_in_flight.load(Ordering::SeqCst),
        2,
        "limit must hold, and be used"
    );
    assert_eq!(server.in_flight.load(Ordering::SeqCst), 0);
    assert!(
        started.elapsed() >= Duration::from_millis(3 * 250),
        "6 sources at 2 per wave"
    );

    // With room for everyone the same search overlaps fully.
    server.max_in_flight.store(0, Ordering::SeqCst);

    let options = SearchAllOptions {
        concurrency: 6,
        ..SearchAllOptions::default()
    };
    let started = Instant::now();
    let answers = collect(&manager, None, options).await;

    assert!(answers.iter().all(|a| a.result.is_ok()));
    assert!(server.max_in_flight.load(Ordering::SeqCst) > 2);
    assert!(started.elapsed() < Duration::from_millis(3 * 250));
}

#[tokio::test]
async fn a_slow_source_times_out_without_holding_up_the_rest() {
    let dir = TempDir::new().unwrap();
    let manager = manager(&dir);

    manager.install(instant("quick", "anime")).await.unwrap();
    manager
        .install(package(
            "stuck",
            "anime",
            "[]",
            "export default { search: () => new Promise(() => {}) };",
        ))
        .await
        .unwrap();

    let options = SearchAllOptions {
        timeout: Duration::from_millis(300),
        ..SearchAllOptions::default()
    };

    let mut order = Vec::new();
    let started = Instant::now();

    manager
        .search_all("q", 1, None, options, |answer| {
            order.push((
                answer.extension.id.clone(),
                answer.result.is_ok(),
                started.elapsed(),
            ));
            true
        })
        .await;

    assert_eq!(order.len(), 2);
    // Answers arrive in completion order: the quick one first.
    assert_eq!((order[0].0.as_str(), order[0].1), ("quick", true));
    assert_eq!((order[1].0.as_str(), order[1].1), ("stuck", false));
    assert!(order[1].2 >= Duration::from_millis(300));
    assert!(started.elapsed() < Duration::from_secs(2));
}

#[tokio::test]
async fn timeout_is_reported_as_a_timeout() {
    let dir = TempDir::new().unwrap();
    let manager = manager(&dir);

    manager
        .install(package(
            "stuck",
            "anime",
            "[]",
            "export default { search: () => new Promise(() => {}) };",
        ))
        .await
        .unwrap();

    let answers = collect(
        &manager,
        None,
        SearchAllOptions {
            timeout: Duration::from_millis(200),
            ..SearchAllOptions::default()
        },
    )
    .await;

    assert!(matches!(answers[0].result, Err(Error::Timeout)));
}

#[tokio::test]
async fn stopping_early_cancels_the_rest() {
    let server = slow_server(Duration::from_millis(300)).await;
    let dir = TempDir::new().unwrap();
    let manager = manager(&dir);

    manager.install(instant("first", "anime")).await.unwrap();

    for i in 0..5 {
        manager
            .install(networked(&format!("net{i}"), &server.origin))
            .await
            .unwrap();
    }

    let options = SearchAllOptions {
        concurrency: 1,
        ..SearchAllOptions::default()
    };

    let mut calls = 0;
    let started = Instant::now();

    manager
        .search_all("q", 1, None, options, |_| {
            calls += 1;
            false
        })
        .await;

    assert_eq!(calls, 1, "no callback after returning false");
    assert!(
        started.elapsed() < Duration::from_millis(1500),
        "{:?}",
        started.elapsed()
    );
}

#[tokio::test]
async fn can_be_limited_to_one_content_type() {
    let dir = TempDir::new().unwrap();
    let manager = manager(&dir);

    manager.install(instant("an1", "anime")).await.unwrap();
    manager.install(instant("an2", "anime")).await.unwrap();
    manager.install(instant("mg1", "manga")).await.unwrap();

    let ids = |answers: Vec<rust_lib_kyounime::extension::manager::SourceSearch>| {
        let mut ids: Vec<String> = answers.into_iter().map(|a| a.extension.id).collect();
        ids.sort();
        ids
    };

    let manga = collect(
        &manager,
        Some(ContentType::Manga),
        SearchAllOptions::default(),
    )
    .await;
    assert_eq!(ids(manga), ["mg1"]);

    let anime = collect(
        &manager,
        Some(ContentType::Anime),
        SearchAllOptions::default(),
    )
    .await;
    assert_eq!(ids(anime), ["an1", "an2"]);

    let all = collect(&manager, None, SearchAllOptions::default()).await;
    assert_eq!(all.len(), 3);
}

#[tokio::test]
async fn no_sources_means_no_callbacks() {
    let dir = TempDir::new().unwrap();
    let manager = manager(&dir);

    let answers = collect(&manager, None, SearchAllOptions::default()).await;

    assert!(answers.is_empty());
}
