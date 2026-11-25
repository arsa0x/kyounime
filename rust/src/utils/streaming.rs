//! The logic behind `search_all_extensions`, free of any Dart-side type so it
//! can be tested with a plain closure.

use crate::api::types::{ContentKind, SourceSearchResult};
use crate::extension::manager::{ExtensionManager, SearchAllOptions};

/// Search every source, handing each answer to `emit` as it arrives.
/// `emit` returns `false` when nobody is listening any more (the Dart side
/// cancelled the stream), which stops the remaining work.
pub(crate) async fn search_all_into(
    manager: &ExtensionManager,
    query: &str,
    page: u32,
    content_kinds: &[ContentKind],
    options: SearchAllOptions,
    mut emit: impl FnMut(SourceSearchResult) -> bool,
) {
    let content_types = content_kinds
        .iter()
        .copied()
        .map(Into::into)
        .collect::<Vec<_>>();

    manager
        .search_all(query, page, &content_types, options, |answer| {
            emit(answer.into())
        })
        .await;
}

#[cfg(test)]
mod tests {
    use std::io::{Cursor, Write};

    use tempfile::TempDir;
    use zip::ZipWriter;
    use zip::write::SimpleFileOptions;

    use super::*;
    use crate::api::types::ErrorKind;
    use crate::extension::manager::ManagerConfig;

    fn package(id: &str, name: &str, content_type: &str, script: &str) -> Vec<u8> {
        let manifest = format!(
            r#"{{"id":"{id}","name":"{name}","version":"1.0.0","api_version":1,
                "content_types":["{content_type}"],"capabilities":["search"]}}"#
        );

        let mut writer = ZipWriter::new(Cursor::new(Vec::new()));

        for (file, text) in [("manifest.json", manifest.as_str()), ("index.js", script)] {
            writer
                .start_file(file, SimpleFileOptions::default())
                .unwrap();
            writer.write_all(text.as_bytes()).unwrap();
        }

        writer.finish().unwrap().into_inner()
    }

    async fn manager_with_sources() -> (TempDir, ExtensionManager) {
        let dir = TempDir::new().unwrap();
        let manager = ExtensionManager::open(ManagerConfig::new(dir.path().join("e"))).unwrap();

        let ok = r#"export default { search: ({ query }) => ({ items: [{ id: 1, title: query }], has_next: true }) };"#;
        let fails = r#"export default { search() { throw new Error("blocked by cloudflare"); } };"#;

        manager
            .install(package("fine", "Fine Source", "anime", ok))
            .await
            .unwrap();
        manager
            .install(package("broken", "Broken Source", "anime", fails))
            .await
            .unwrap();
        manager
            .install(package("manga", "Manga Source", "manga", ok))
            .await
            .unwrap();

        (dir, manager)
    }

    async fn collect(manager: &ExtensionManager, kinds: &[ContentKind]) -> Vec<SourceSearchResult> {
        let mut results = Vec::new();

        search_all_into(
            manager,
            "naruto",
            1,
            kinds,
            SearchAllOptions::default(),
            |r| {
                results.push(r);
                true
            },
        )
        .await;

        results.sort_by(|a, b| a.extension_id.cmp(&b.extension_id));
        results
    }

    #[tokio::test]
    async fn successes_and_failures_become_dart_results() {
        let (_dir, manager) = manager_with_sources().await;
        let results = collect(&manager, &[]).await;

        let ids: Vec<&str> = results.iter().map(|r| r.extension_id.as_str()).collect();
        assert_eq!(ids, ["broken", "fine", "manga"]);

        let broken = &results[0];
        assert_eq!(broken.extension_name, "Broken Source");
        assert!(broken.page.is_none());

        let error = broken.error.as_ref().unwrap();
        assert_eq!(error.kind, ErrorKind::Script);
        assert_eq!(error.extension_id.as_deref(), Some("broken"));
        assert!(error.message.contains("blocked by cloudflare"));

        let fine = &results[1];
        assert_eq!(fine.extension_name, "Fine Source");
        assert!(fine.error.is_none());

        let page = fine.page.as_ref().unwrap();
        assert!(page.has_next);
        assert_eq!(
            (page.items[0].id.as_str(), page.items[0].title.as_str()),
            ("1", "naruto")
        );
    }

    #[tokio::test]
    async fn the_content_kind_filter_applies() {
        let (_dir, manager) = manager_with_sources().await;

        let manga = collect(&manager, &[ContentKind::Manga]).await;
        assert_eq!(manga.len(), 1);
        assert_eq!(manga[0].extension_id, "manga");

        assert_eq!(collect(&manager, &[ContentKind::Anime]).await.len(), 2);
    }

    #[tokio::test]
    async fn a_closed_stream_stops_the_work() {
        let (_dir, manager) = manager_with_sources().await;
        let mut delivered = 0;

        // The Dart side cancelled: the sink rejects the first value.
        search_all_into(&manager, "q", 1, &[], SearchAllOptions::default(), |_| {
            delivered += 1;
            false
        })
        .await;

        assert_eq!(delivered, 1, "nothing may be sent after the sink closed");
    }
}
