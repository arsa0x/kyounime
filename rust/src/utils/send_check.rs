//! Compile-time checks only. flutter_rust_bridge runs async functions on a
//! thread pool, so every future they return must be `Send`. If a change makes
//! one non-`Send` (holding an `Rc`, a `MutexGuard` across an `.await`, ...),
//! this file stops compiling, instead of the generated bridge code.

#![cfg(test)]

use std::future::Future;

use crate::api::catalog::*;
use crate::api::extensions::*;
use crate::api::media::*;
use crate::api::types::*;
use crate::frb_generated::StreamSink;

fn is_send<F: Future + Send>(_: F) {}

#[allow(dead_code)]
fn api_futures_are_send(sink: StreamSink<SourceSearchResult>) {
    is_send(install_extension(Vec::new()));
    is_send(install_extension_from_file(String::new()));
    is_send(uninstall_extension(String::new()));
    is_send(rescan_extensions());
    is_send(fetch_ongoing(String::new(), 1));
    is_send(fetch_trending(String::new(), 1));
    is_send(search_extension(String::new(), String::new(), 1));
    is_send(fetch_genres(String::new(), ContentKind::Anime));
    is_send(search_by_genre(
        String::new(),
        String::new(),
        ContentKind::Anime,
        1,
    ));
    is_send(fetch_details(String::new(), String::new()));
    is_send(fetch_sources(String::new(), String::new(), String::new()));
    is_send(resolve_media(
        String::new(),
        MediaSource {
            url: String::new(),
            label: None,
            headers: Default::default(),
            format: None,
        },
    ));
    is_send(fetch_catalog(None));
    is_send(install_catalog_extension(None, String::new()));
    is_send(search_all_extensions(
        String::new(),
        1,
        &[],
        None,
        None,
        sink,
    ));
}
