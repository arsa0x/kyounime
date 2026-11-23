#![allow(dead_code)]

use std::io::{Cursor, Write};
use std::path::PathBuf;
use std::sync::OnceLock;

use rust_lib_kyounime::api::extensions::init_extensions_with;
use rust_lib_kyounime::api::types::ExtensionsConfig;
use tempfile::TempDir;
use zip::ZipWriter;
use zip::write::SimpleFileOptions;

static ROOT: OnceLock<TempDir> = OnceLock::new();

/// Initialize the extension system once per test binary, in a temp folder.
/// Returns the extensions root.
pub fn init(idle_timeout_secs: u32) -> PathBuf {
    ROOT.get_or_init(|| {
        let dir = TempDir::new().unwrap();

        init_extensions_with(ExtensionsConfig {
            root_dir: dir.path().join("extensions").display().to_string(),
            max_running: 8,
            idle_timeout_secs,
            call_timeout_secs: 1,
        })
        .unwrap();

        dir
    })
    .path()
    .join("extensions")
}

pub fn zip_of(entries: &[(&str, &str)]) -> Vec<u8> {
    let mut writer = ZipWriter::new(Cursor::new(Vec::new()));

    for (name, text) in entries {
        writer
            .start_file(*name, SimpleFileOptions::default())
            .unwrap();
        writer.write_all(text.as_bytes()).unwrap();
    }

    writer.finish().unwrap().into_inner()
}

pub fn manifest(
    id: &str,
    version: &str,
    content_type: &str,
    capabilities: &str,
    origins: &str,
) -> String {
    format!(
        r#"{{"id":"{id}","name":"{id}","version":"{version}","api_version":1,
            "content_types":["{content_type}"],"capabilities":{capabilities},"allowed_origins":{origins}}}"#
    )
}

pub fn package(id: &str, capabilities: &str, script: &str) -> Vec<u8> {
    zip_of(&[
        (
            "manifest.json",
            &manifest(id, "1.0.0", "anime", capabilities, "[]"),
        ),
        ("index.js", script),
    ])
}
