//! Resolver packages end to end: installed extensions that claim embed hosts
//! and are asked by `resolve_media` before the built-in resolvers.

mod common;

use std::collections::HashMap;

use common::{init, zip_of};
use rust_lib_kyounime::api::extensions::*;
use rust_lib_kyounime::api::media::resolve_media;
use rust_lib_kyounime::api::types::*;

/// A resolver package: only `resolve`, plus the hosts it claims.
fn resolver(id: &str, hosts: &str, script: &str) -> Vec<u8> {
    zip_of(&[
        (
            "manifest.json",
            &format!(
                r#"{{"id":"{id}","name":"{id}","version":"1.0.0","api_version":1,
                    "content_types":["anime"],"capabilities":["resolve"],
                    "resolve_hosts":{hosts}}}"#
            ),
        ),
        ("index.js", script),
    ])
}

fn embed(url: &str) -> MediaSource {
    MediaSource {
        url: url.into(),
        label: Some("Server 1".into()),
        headers: HashMap::from([
            ("Referer".into(), "https://source.test/ep".into()),
            ("Cookie".into(), "session=secret".into()),
            ("Authorization".into(), "Bearer secret".into()),
        ]),
        format: None,
    }
}

/// Echoes what the package was given in `label`, so tests can see it.
const GENERAL: &str = r#"export default {
    resolve: ({ url, label, headers }) => ({
        url: "https://cdn.test/general/master.txt",
        format: "hls",
        label: label + " | " + Object.keys(headers).sort().join(","),
        headers: { Referer: url },
    }),
};"#;

/// Handles one host, but declines anything under /skip/.
const EXACT: &str = r#"export default {
    resolve: ({ url }) =>
        url.includes("/skip/") ? null : { url: "https://cdn.test/exact/v.mp4" },
};"#;

const BROKEN: &str = r#"export default {
    resolve: () => { throw new Error("provider layout changed"); },
};"#;

async fn install_all() {
    init(300);

    for package in [
        resolver("rp-general", r#"["*.embed.test"]"#, GENERAL),
        resolver("rp-exact", r#"["player.embed.test"]"#, EXACT),
        resolver("rp-broken", r#"["broken.other.test"]"#, BROKEN),
    ] {
        install_extension(package).await.unwrap();
    }
}

#[tokio::test]
async fn resolver_packages_resolve_embed_pages_end_to_end() {
    install_all().await;

    // The wildcard package handles any subdomain. It sees only the headers an
    // embed page needs, and its result is normalized for the player.
    let media = resolve_media(embed("https://s1.embed.test/e/1"))
        .await
        .unwrap();

    assert_eq!(media.url, "https://cdn.test/general/master.txt");
    assert_eq!(media.format, MediaFormat::Hls);
    assert_eq!(media.label.as_deref(), Some("Server 1 | referer"));
    assert_eq!(media.headers["referer"], "https://s1.embed.test/e/1");

    // An exact claim beats the wildcard...
    let media = resolve_media(embed("https://player.embed.test/e/1"))
        .await
        .unwrap();
    assert_eq!(media.url, "https://cdn.test/exact/v.mp4");
    assert_eq!(media.format, MediaFormat::Mp4);

    // ...but declining (null) hands the page to the next package.
    let media = resolve_media(embed("https://player.embed.test/skip/1"))
        .await
        .unwrap();
    assert_eq!(media.url, "https://cdn.test/general/master.txt");
}

#[tokio::test]
async fn unclaimed_and_failing_pages_report_why() {
    install_all().await;

    // Nobody claims the host: same error as before packages existed.
    let error = resolve_media(embed("https://nobody.test/e/1"))
        .await
        .unwrap_err();
    assert_eq!(error.kind, ErrorKind::UnsupportedMedia);

    // The only package that claims it throws: the user sees which one and why.
    let error = resolve_media(embed("https://broken.other.test/e/1"))
        .await
        .unwrap_err();
    assert_eq!(error.kind, ErrorKind::MediaResolve);
    assert!(error.message.contains("rp-broken"), "{}", error.message);
    assert!(
        error.message.contains("provider layout changed"),
        "{}",
        error.message
    );
}

#[tokio::test]
async fn direct_urls_never_wake_a_package() {
    install_all().await;

    let media = resolve_media(embed("https://player.embed.test/v/index.m3u8"))
        .await
        .unwrap();

    // Returned as is, with every header: the player needs the source's headers.
    assert_eq!(media.url, "https://player.embed.test/v/index.m3u8");
    assert_eq!(media.headers["Cookie"], "session=secret");
}

#[tokio::test]
async fn a_disabled_package_is_not_asked() {
    install_all().await;

    set_extension_enabled("rp-exact".into(), false).unwrap();
    let media = resolve_media(embed("https://player.embed.test/e/9"))
        .await
        .unwrap();
    set_extension_enabled("rp-exact".into(), true).unwrap();

    assert_eq!(media.url, "https://cdn.test/general/master.txt");
}

#[tokio::test]
async fn resolver_packages_are_listed_with_the_resolve_capability() {
    install_all().await;

    let listed = list_extensions().unwrap();
    let package = listed.iter().find(|info| info.id == "rp-general").unwrap();

    assert_eq!(package.capabilities, [CapabilityKind::Resolve]);

    // They are not sources: nothing to browse or search.
    let searchable = list_extensions_supporting(CapabilityKind::Search, &[]).unwrap();
    assert!(searchable.iter().all(|info| !info.id.starts_with("rp-")));
}
