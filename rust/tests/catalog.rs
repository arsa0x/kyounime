//! Catalog browsing and installing, against a local HTTP server.

use std::collections::HashMap;
use std::io::{Cursor, Write};
use std::sync::{Arc, Mutex};

use rust_lib_kyounime::extension::catalog::{CatalogClient, sha256_hex};
use rust_lib_kyounime::extension::error::Error;
use rust_lib_kyounime::extension::manager::{ExtensionManager, ManagerConfig};
use rust_lib_kyounime::extension::package::MAX_PACKAGE_BYTES;
use tempfile::TempDir;
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use tokio::net::TcpListener;
use zip::ZipWriter;
use zip::write::SimpleFileOptions;

#[derive(Clone)]
enum Reply {
    Ok(Vec<u8>),
    Status(u16),
    Redirect(String),
    /// Streams `n` bytes without announcing a length.
    Endless(usize),
}

struct Server {
    origin: String,
    routes: Arc<Mutex<HashMap<String, Reply>>>,
}

impl Server {
    async fn start() -> Self {
        let listener = TcpListener::bind("127.0.0.1:0").await.unwrap();
        let origin = format!("http://{}", listener.local_addr().unwrap());
        let routes: Arc<Mutex<HashMap<String, Reply>>> = Arc::default();
        let shared = routes.clone();

        tokio::spawn(async move {
            loop {
                let (mut socket, _) = listener.accept().await.unwrap();
                let routes = shared.clone();

                tokio::spawn(async move {
                    let mut buffer = [0u8; 4096];
                    let n = socket.read(&mut buffer).await.unwrap_or(0);
                    let request = String::from_utf8_lossy(&buffer[..n]).into_owned();
                    let path = request.split_whitespace().nth(1).unwrap_or("/").to_string();
                    let reply = routes
                        .lock()
                        .unwrap()
                        .get(&path)
                        .cloned()
                        .unwrap_or(Reply::Status(404));

                    let _ = match reply {
                        Reply::Ok(body) => {
                            let head = format!(
                                "HTTP/1.1 200 OK\r\ncontent-length: {}\r\nconnection: close\r\n\r\n",
                                body.len()
                            );
                            socket.write_all(head.as_bytes()).await.ok();
                            socket.write_all(&body).await
                        }
                        Reply::Status(code) => {
                            let head = format!(
                                "HTTP/1.1 {code} X\r\ncontent-length: 0\r\nconnection: close\r\n\r\n"
                            );
                            socket.write_all(head.as_bytes()).await
                        }
                        Reply::Redirect(to) => {
                            let head = format!(
                                "HTTP/1.1 302 Found\r\nlocation: {to}\r\ncontent-length: 0\r\nconnection: close\r\n\r\n"
                            );
                            socket.write_all(head.as_bytes()).await
                        }
                        Reply::Endless(total) => {
                            socket
                                .write_all(b"HTTP/1.1 200 OK\r\nconnection: close\r\n\r\n")
                                .await
                                .ok();
                            let chunk = vec![0u8; 64 * 1024];
                            let mut sent = 0;
                            let mut result = Ok(());
                            while sent < total && result.is_ok() {
                                result = socket.write_all(&chunk).await;
                                sent += chunk.len();
                            }
                            result
                        }
                    };
                    let _ = socket.shutdown().await;
                });
            }
        });

        Self { origin, routes }
    }

    fn serve(&self, path: &str, reply: Reply) {
        self.routes.lock().unwrap().insert(path.to_string(), reply);
    }

    fn url(&self, path: &str) -> String {
        format!("{}{path}", self.origin)
    }
}

fn package(id: &str, version: &str) -> Vec<u8> {
    let mut writer = ZipWriter::new(Cursor::new(Vec::new()));
    let manifest = format!(
        r#"{{"id":"{id}","name":"{id}","version":"{version}","api_version":1,
            "content_types":["anime"],"capabilities":["search"]}}"#
    );

    writer
        .start_file("manifest.json", SimpleFileOptions::default())
        .unwrap();
    writer.write_all(manifest.as_bytes()).unwrap();
    writer
        .start_file("index.js", SimpleFileOptions::default())
        .unwrap();
    writer
        .write_all(format!(r#"export default {{ search: () => ({{ items: [{{ id: "1", title: "{id} {version}" }}] }}) }};"#).as_bytes())
        .unwrap();

    writer.finish().unwrap().into_inner()
}

fn entry(server: &Server, id: &str, version: &str, zip: &[u8], path: &str) -> serde_json::Value {
    serde_json::json!({
        "id": id, "name": id, "version": version, "description": "d", "api_version": 1,
        "content_types": ["anime"], "capabilities": ["search"],
        "package": { "url": server.url(path), "sha256": sha256_hex(zip) }
    })
}

fn publish(server: &Server, entries: Vec<serde_json::Value>) {
    let body =
        serde_json::to_vec(&serde_json::json!({ "schema_version": 1, "extensions": entries }))
            .unwrap();

    server.serve("/catalog.json", Reply::Ok(body));
}

fn client(server: &Server) -> CatalogClient {
    CatalogClient::new(Some(&server.url("/catalog.json"))).unwrap()
}

fn manager(dir: &TempDir) -> ExtensionManager {
    ExtensionManager::open(ManagerConfig::new(dir.path().join("extensions"))).unwrap()
}

#[tokio::test]
async fn lists_the_catalog() {
    let server = Server::start().await;
    let zip = package("site", "1.0.0");

    publish(
        &server,
        vec![entry(&server, "site", "1.0.0", &zip, "/site.zip")],
    );

    let catalog = client(&server).fetch().await.unwrap();

    assert_eq!(catalog.entries.len(), 1);
    assert_eq!(catalog.entries[0].id, "site");
}

#[tokio::test]
async fn installs_a_package_following_redirects() {
    let server = Server::start().await;
    let dir = TempDir::new().unwrap();
    let manager = manager(&dir);
    let zip = package("site", "1.0.0");

    // Like GitHub releases: the listed URL redirects to the real file.
    server.serve(
        "/releases/site.zip",
        Reply::Redirect("/cdn/site.zip".into()),
    );
    server.serve("/cdn/site.zip", Reply::Ok(zip.clone()));
    publish(
        &server,
        vec![entry(&server, "site", "1.0.0", &zip, "/releases/site.zip")],
    );

    let outcome = manager
        .install_from_catalog(&client(&server), "site")
        .await
        .unwrap();

    assert_eq!(outcome.manifest.id, "site");
    assert_eq!(outcome.previous_version, None);
    assert_eq!(manager.list().len(), 1);

    let page = manager.search("site", "q", 1).await.unwrap();
    assert_eq!(page.items[0].title, "site 1.0.0");
}

#[tokio::test]
async fn updating_replaces_the_installed_version() {
    let server = Server::start().await;
    let dir = TempDir::new().unwrap();
    let manager = manager(&dir);

    let v1 = package("site", "1.0.0");
    server.serve("/site.zip", Reply::Ok(v1.clone()));
    publish(
        &server,
        vec![entry(&server, "site", "1.0.0", &v1, "/site.zip")],
    );
    manager
        .install_from_catalog(&client(&server), "site")
        .await
        .unwrap();

    let v2 = package("site", "1.1.0");
    server.serve("/site.zip", Reply::Ok(v2.clone()));
    publish(
        &server,
        vec![entry(&server, "site", "1.1.0", &v2, "/site.zip")],
    );

    let catalog = client(&server).fetch().await.unwrap();
    let installed = manager.get("site").unwrap().version;
    assert!(catalog.find("site").unwrap().is_update_for(&installed));

    let outcome = manager
        .install_from_catalog(&client(&server), "site")
        .await
        .unwrap();
    assert_eq!(outcome.previous_version.as_deref(), Some("1.0.0"));
    assert_eq!(manager.get("site").unwrap().version, "1.1.0");
}

#[tokio::test]
async fn a_package_that_does_not_match_its_checksum_is_never_installed() {
    let server = Server::start().await;
    let dir = TempDir::new().unwrap();
    let manager = manager(&dir);
    let honest = package("site", "1.0.0");
    let tampered = package("site", "1.0.0 ");

    server.serve("/site.zip", Reply::Ok(tampered));
    publish(
        &server,
        vec![entry(&server, "site", "1.0.0", &honest, "/site.zip")],
    );

    let error = manager
        .install_from_catalog(&client(&server), "site")
        .await
        .unwrap_err();

    assert_eq!(error, Error::ChecksumMismatch);
    assert!(manager.list().is_empty());
}

#[tokio::test]
async fn the_package_must_be_what_the_catalog_says_it_is() {
    let server = Server::start().await;
    let dir = TempDir::new().unwrap();
    let manager = manager(&dir);

    // Correct checksum, but the zip holds another extension / version.
    let other = package("other", "1.0.0");
    server.serve("/a.zip", Reply::Ok(other.clone()));
    let old = package("site", "0.9.0");
    server.serve("/b.zip", Reply::Ok(old.clone()));

    publish(
        &server,
        vec![
            entry(&server, "site", "1.0.0", &other, "/a.zip"),
            entry(&server, "site-b", "1.0.0", &old, "/b.zip"),
        ],
    );

    for id in ["site", "site-b"] {
        let error = manager
            .install_from_catalog(&client(&server), id)
            .await
            .unwrap_err();
        assert!(matches!(error, Error::Catalog(_)), "{id}: {error:?}");
    }
    assert!(manager.list().is_empty());
}

#[tokio::test]
async fn unknown_and_incompatible_extensions_are_refused() {
    let server = Server::start().await;
    let dir = TempDir::new().unwrap();
    let manager = manager(&dir);
    let zip = package("site", "1.0.0");
    let mut future = entry(&server, "site", "1.0.0", &zip, "/site.zip");
    future["api_version"] = 2.into();

    publish(&server, vec![future]);

    assert!(matches!(
        manager.install_from_catalog(&client(&server), "nope").await,
        Err(Error::Catalog(message)) if message.contains("not in the catalog")
    ));
    assert!(matches!(
        manager.install_from_catalog(&client(&server), "site").await,
        Err(Error::Incompatible { api_version: 2, .. })
    ));
}

#[tokio::test]
async fn network_problems_are_reported_as_network_errors() {
    let server = Server::start().await;
    let dir = TempDir::new().unwrap();
    let manager = manager(&dir);
    let zip = package("site", "1.0.0");

    publish(
        &server,
        vec![entry(&server, "site", "1.0.0", &zip, "/missing.zip")],
    );

    // HTTP error status.
    assert!(matches!(
        manager.install_from_catalog(&client(&server), "site").await,
        Err(Error::Network(message)) if message.contains("404")
    ));

    // A redirect to a plain-http, non-local address is refused.
    server.serve(
        "/missing.zip",
        Reply::Redirect("http://example.invalid/site.zip".into()),
    );
    assert!(matches!(
        manager.install_from_catalog(&client(&server), "site").await,
        Err(Error::Network(message)) if message.contains("non-https")
    ));

    // Nothing is listening.
    let dead = CatalogClient::new(Some("http://127.0.0.1:1/catalog.json")).unwrap();
    assert!(matches!(dead.fetch().await, Err(Error::Network(_))));

    // The catalog itself is broken.
    server.serve("/catalog.json", Reply::Ok(b"<html>oops</html>".to_vec()));
    assert!(matches!(
        client(&server).fetch().await,
        Err(Error::Catalog(_))
    ));
    assert!(manager.list().is_empty());
}

#[tokio::test]
async fn oversized_downloads_are_cut_off() {
    let server = Server::start().await;
    let dir = TempDir::new().unwrap();
    let manager = manager(&dir);
    let zip = package("site", "1.0.0");

    publish(
        &server,
        vec![entry(&server, "site", "1.0.0", &zip, "/big.zip")],
    );

    // Announced up front.
    server.serve("/big.zip", Reply::Ok(vec![0u8; MAX_PACKAGE_BYTES + 1]));
    assert!(matches!(
        manager.install_from_catalog(&client(&server), "site").await,
        Err(Error::Network(message)) if message.contains("larger")
    ));

    // Not announced: stopped while streaming.
    server.serve("/big.zip", Reply::Endless(MAX_PACKAGE_BYTES + 1024 * 1024));
    assert!(matches!(
        manager.install_from_catalog(&client(&server), "site").await,
        Err(Error::Network(message)) if message.contains("larger")
    ));

    assert!(manager.list().is_empty());
}
