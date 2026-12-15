//! The catalog functions as Dart calls them (global state, so this lives in
//! its own test binary).

use std::io::{Cursor, Write};
use std::sync::{Arc, Mutex};

use rust_lib_kyounime::api::catalog::*;
use rust_lib_kyounime::api::extensions::*;
use rust_lib_kyounime::api::types::*;
use rust_lib_kyounime::extension::catalog::sha256_hex;
use tempfile::TempDir;
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use tokio::net::TcpListener;
use zip::ZipWriter;
use zip::write::SimpleFileOptions;

fn package(version: &str) -> Vec<u8> {
    let mut writer = ZipWriter::new(Cursor::new(Vec::new()));
    let manifest = format!(
        r#"{{"id":"site","name":"Site","version":"{version}","api_version":1,
            "content_types":["manga"],"capabilities":["search"]}}"#
    );

    writer
        .start_file("manifest.json", SimpleFileOptions::default())
        .unwrap();
    writer.write_all(manifest.as_bytes()).unwrap();
    writer
        .start_file("index.js", SimpleFileOptions::default())
        .unwrap();
    writer
        .write_all(b"export default { search: () => ({ items: [] }) };")
        .unwrap();

    writer.finish().unwrap().into_inner()
}

type Files = Arc<Mutex<Vec<(String, Vec<u8>)>>>;

#[tokio::test]
async fn browse_install_update() {
    let dir = TempDir::new().unwrap();
    init_extensions(dir.path().join("ext").to_string_lossy().into_owned()).unwrap();

    let files: Files = Arc::default();
    let listener = TcpListener::bind("127.0.0.1:0").await.unwrap();
    let origin = format!("http://{}", listener.local_addr().unwrap());
    let shared = files.clone();

    tokio::spawn(async move {
        loop {
            let (mut socket, _) = listener.accept().await.unwrap();
            let files = shared.clone();

            tokio::spawn(async move {
                let mut buffer = [0u8; 2048];
                let n = socket.read(&mut buffer).await.unwrap_or(0);
                let request = String::from_utf8_lossy(&buffer[..n]).into_owned();
                let path = request.split_whitespace().nth(1).unwrap_or("/").to_string();
                let body = files
                    .lock()
                    .unwrap()
                    .iter()
                    .find(|(p, _)| *p == path)
                    .map(|(_, b)| b.clone());
                let (status, body) = match body {
                    Some(body) => ("200 OK", body),
                    None => ("404 Not Found", Vec::new()),
                };
                let head = format!(
                    "HTTP/1.1 {status}\r\ncontent-length: {}\r\nconnection: close\r\n\r\n",
                    body.len()
                );
                let _ = socket.write_all(head.as_bytes()).await;
                let _ = socket.write_all(&body).await;
                let _ = socket.shutdown().await;
            });
        }
    });

    let publish = |version: &str| {
        let zip = package(version);
        let catalog = serde_json::json!({ "schema_version": 1, "extensions": [{
            "id": "site", "name": "Site", "version": version, "description": "A site.",
            "api_version": 1, "content_types": ["manga"], "capabilities": ["search"],
            "package": { "url": format!("{origin}/site.zip"), "sha256": sha256_hex(&zip) }
        }]});

        *files.lock().unwrap() = vec![
            (
                "/catalog.json".into(),
                serde_json::to_vec(&catalog).unwrap(),
            ),
            ("/site.zip".into(), zip),
        ];
    };
    let url = Some(format!("{origin}/catalog.json"));

    // Not installed yet.
    publish("1.0.0");
    let listing = fetch_catalog(url.clone()).await.unwrap();
    assert_eq!(listing.skipped, 0);
    let site = &listing.extensions[0];
    assert_eq!((site.id.as_str(), site.version.as_str()), ("site", "1.0.0"));
    assert_eq!(site.content_kinds, [ContentKind::Manga]);
    assert_eq!(site.capabilities, [CapabilityKind::Search]);
    assert_eq!(
        (
            site.installed_version.clone(),
            site.update_available,
            site.compatible
        ),
        (None, false, true)
    );

    // Install.
    let result = install_catalog_extension(url.clone(), "site".into())
        .await
        .unwrap();
    assert_eq!(result.extension.version, "1.0.0");
    assert_eq!(result.previous_version, None);
    assert_eq!(list_extensions().unwrap().len(), 1);

    // Up to date.
    let listing = fetch_catalog(url.clone()).await.unwrap();
    assert_eq!(
        listing.extensions[0].installed_version.as_deref(),
        Some("1.0.0")
    );
    assert!(!listing.extensions[0].update_available);

    // A newer version appears, then is installed.
    publish("1.2.0");
    let listing = fetch_catalog(url.clone()).await.unwrap();
    assert!(listing.extensions[0].update_available);

    let result = install_catalog_extension(url.clone(), "site".into())
        .await
        .unwrap();
    assert_eq!(result.previous_version.as_deref(), Some("1.0.0"));

    // Errors carry kinds and the extension id.
    let error = install_catalog_extension(url.clone(), "ghost".into())
        .await
        .unwrap_err();
    assert_eq!(
        (error.kind, error.extension_id.as_deref()),
        (ErrorKind::InvalidCatalog, Some("ghost"))
    );

    *files.lock().unwrap() = vec![("/catalog.json".into(), b"nope".to_vec())];
    assert_eq!(
        fetch_catalog(url).await.unwrap_err().kind,
        ErrorKind::InvalidCatalog
    );
    assert_eq!(
        fetch_catalog(Some("http://127.0.0.1:1/c.json".into()))
            .await
            .unwrap_err()
            .kind,
        ErrorKind::Network
    );
    assert_eq!(
        fetch_catalog(Some("http://example.com/c.json".into()))
            .await
            .unwrap_err()
            .kind,
        ErrorKind::InvalidCatalog
    );
    assert!(default_catalog_url().starts_with("https://"));
}
