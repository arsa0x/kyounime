//! `resolve_media` end to end: an embed page goes back to the extension that
//! returned it.

mod common;

use std::collections::HashMap;

use common::{init, zip_of};
use rust_lib_kyounime::api::extensions::*;
use rust_lib_kyounime::api::media::resolve_media;
use rust_lib_kyounime::api::types::*;

fn site(id: &str, capabilities: &str, script: &str) -> Vec<u8> {
    zip_of(&[
        (
            "manifest.json",
            &format!(
                r#"{{"id":"{id}","name":"{id}","version":"1.0.0","api_version":1,
                    "content_types":["anime"],"capabilities":{capabilities}}}"#
            ),
        ),
        ("index.js", script),
    ])
}

fn embed(url: &str) -> MediaSource {
    MediaSource {
        url: url.into(),
        label: Some("Server 1".into()),
        headers: HashMap::from([("referer".into(), "https://source.test/ep".into())]),
        format: None,
    }
}

const RESOLVING: &str = r#"export default {
    media: () => [],
    resolve: ({ url, label, headers }) => {
        if (url.includes("/skip/")) return null;
        if (url.includes("/broken/")) throw new Error("provider layout changed");
        return {
            url: "https://cdn.test/v/master.txt",
            format: "hls",
            label,
            headers: { Referer: url, "X-From": headers.referer },
        };
    },
};"#;

const MEDIA_ONLY: &str = r#"export default { media: () => [] };"#;

async fn install_all() {
    init(300);

    for package in [
        site("resolving-site", r#"["media","resolve"]"#, RESOLVING),
        site("plain-site", r#"["media"]"#, MEDIA_ONLY),
    ] {
        install_extension(package).await.unwrap();
    }
}

#[tokio::test]
async fn an_extension_resolves_its_own_embed_pages() {
    install_all().await;

    let media = resolve_media("resolving-site".into(), embed("https://player.test/e/1"))
        .await
        .unwrap();

    assert_eq!(media.url, "https://cdn.test/v/master.txt");
    assert_eq!(media.format, MediaFormat::Hls);
    assert_eq!(media.label.as_deref(), Some("Server 1"));
    assert_eq!(media.headers["referer"], "https://player.test/e/1");
    assert_eq!(media.headers["x-from"], "https://source.test/ep");
}

#[tokio::test]
async fn pages_nothing_can_resolve_report_why() {
    install_all().await;

    // No resolve capability, and one that declines: both are unsupported.
    for (id, url) in [
        ("plain-site", "https://player.test/e/1"),
        ("resolving-site", "https://player.test/skip/1"),
    ] {
        let error = resolve_media(id.into(), embed(url)).await.unwrap_err();
        assert_eq!(error.kind, ErrorKind::UnsupportedMedia, "{id}");
    }

    let error = resolve_media(
        "resolving-site".into(),
        embed("https://player.test/broken/1"),
    )
    .await
    .unwrap_err();
    assert_eq!(error.kind, ErrorKind::MediaResolve);
    assert!(
        error.message.contains("provider layout changed"),
        "{}",
        error.message
    );
}
