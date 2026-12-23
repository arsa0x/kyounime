//! The Flutter-facing media API (no network: only direct URLs and errors).

use std::collections::HashMap;

use rust_lib_kyounime::api::media::resolve_media;
use rust_lib_kyounime::api::types::{
    ErrorKind, ExtensionError, MediaFormat, MediaSource, ResolvedMedia,
};

/// Direct URLs never consult the extension, so its id does not matter here.
async fn resolve(source: MediaSource) -> Result<ResolvedMedia, ExtensionError> {
    resolve_media("site".into(), source).await
}

fn source(url: &str) -> MediaSource {
    MediaSource {
        url: url.into(),
        label: Some("720p".into()),
        headers: HashMap::from([("referer".into(), "https://site.test/ep".into())]),
        format: None,
    }
}

#[tokio::test]
async fn direct_urls_resolve_unchanged_without_initialization() {
    let media = resolve(source("https://cdn.test/v/index.m3u8?t=1"))
        .await
        .unwrap();

    assert_eq!(media.url, "https://cdn.test/v/index.m3u8?t=1");
    assert_eq!(media.format, MediaFormat::Hls);
    assert_eq!(media.label.as_deref(), Some("720p"));
    assert_eq!(media.headers["referer"], "https://site.test/ep");

    let mp4 = resolve(source("https://cdn.test/v.mp4")).await.unwrap();
    assert_eq!(mp4.format, MediaFormat::Mp4);
}

#[tokio::test]
async fn a_format_hint_makes_an_extensionless_url_playable_as_is() {
    let hinted = MediaSource {
        format: Some(MediaFormat::Hls),
        ..source("https://cdn.test/hls/abc/master.txt")
    };

    let media = resolve(hinted).await.unwrap();

    assert_eq!(media.url, "https://cdn.test/hls/abc/master.txt");
    assert_eq!(media.format, MediaFormat::Hls);
    assert_eq!(media.headers["referer"], "https://site.test/ep");

    let unhinted = resolve(source("https://cdn.test/hls/abc/master.txt")).await;
    assert_eq!(unhinted.unwrap_err().kind, ErrorKind::UnsupportedMedia);
}

#[tokio::test]
async fn unsupported_and_invalid_sources_have_their_own_kind() {
    let unknown = resolve(source("https://nowhere.test/embed/1"))
        .await
        .unwrap_err();
    assert_eq!(unknown.kind, ErrorKind::UnsupportedMedia);

    let invalid = resolve(source("file:///etc/passwd")).await.unwrap_err();
    assert_eq!(invalid.kind, ErrorKind::UnsupportedMedia);
}

#[test]
fn media_resolve_failures_are_a_separate_kind() {
    use rust_lib_kyounime::media::MediaResolveError;

    let error = ExtensionError::from(MediaResolveError::StreamNotFound);
    assert_eq!(error.kind, ErrorKind::MediaResolve);
    assert!(error.message.contains("playable source"));

    let error = ExtensionError::from(MediaResolveError::Request("offline".into()));
    assert_eq!(error.kind, ErrorKind::MediaResolve);
}
