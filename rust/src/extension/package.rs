//! Reading and safely extracting extension zip files.
//!
//! A package is untrusted input, so every limit is enforced on the bytes
//! actually read, never on sizes the archive claims for itself.

use std::collections::BTreeSet;
use std::fs::{self, File};
use std::io::{self, Cursor, Read};
use std::path::Path;

use zip::ZipArchive;

use crate::extension::error::{Error, Result};
use crate::extension::manifest::Manifest;

/// Largest accepted zip file.
pub const MAX_PACKAGE_BYTES: usize = 16 * 1024 * 1024;
/// Most entries (files and folders) an archive may contain.
const MAX_ENTRIES: usize = 256;
/// Largest single file after decompression.
const MAX_FILE_BYTES: u64 = 4 * 1024 * 1024;
/// Largest total size after decompression.
const MAX_TOTAL_BYTES: u64 = 16 * 1024 * 1024;
/// Largest `manifest.json`.
pub const MAX_MANIFEST_BYTES: u64 = 64 * 1024;

pub struct Package {
    archive: ZipArchive<Cursor<Vec<u8>>>,
    /// Either empty (files at the top level) or `"folder/"` when the zip
    /// wraps everything in a single folder, as "compress this folder" does.
    prefix: String,
}

fn package_error(message: impl std::fmt::Display) -> Error {
    Error::Package(message.to_string())
}

impl Package {
    pub fn open(bytes: Vec<u8>) -> Result<Self> {
        if bytes.len() > MAX_PACKAGE_BYTES {
            return Err(package_error(format!(
                "the zip is larger than {} MiB",
                MAX_PACKAGE_BYTES / 1024 / 1024
            )));
        }

        let archive = ZipArchive::new(Cursor::new(bytes))
            .map_err(|e| package_error(format!("not a valid zip file: {e}")))?;

        if archive.len() > MAX_ENTRIES {
            return Err(package_error(format!(
                "the zip has more than {MAX_ENTRIES} entries"
            )));
        }

        let prefix = find_prefix(&archive)?;

        Ok(Self { archive, prefix })
    }

    /// Read and validate `manifest.json` without extracting anything.
    pub fn manifest(&mut self) -> Result<Manifest> {
        let name = format!("{}manifest.json", self.prefix);

        let file = self
            .archive
            .by_name(&name)
            .map_err(|e| package_error(format!("cannot read manifest.json: {e}")))?;

        let mut json = String::new();

        file.take(MAX_MANIFEST_BYTES + 1)
            .read_to_string(&mut json)
            .map_err(|e| package_error(format!("cannot read manifest.json: {e}")))?;

        if json.len() as u64 > MAX_MANIFEST_BYTES {
            return Err(package_error("manifest.json is too large"));
        }

        Manifest::parse(&json)
    }

    /// Extract the package into `dest`, which should be a new, empty folder.
    ///
    /// Rejects paths that escape `dest` (zip-slip), symlinks, duplicate
    /// entries, and archives that expand beyond the size limits.
    pub fn extract_to(&mut self, dest: &Path) -> Result<()> {
        fs::create_dir_all(dest)?;

        let mut total: u64 = 0;

        for index in 0..self.archive.len() {
            let mut file = self
                .archive
                .by_index(index)
                .map_err(|e| package_error(format!("cannot read entry {index}: {e}")))?;

            let raw_name = file
                .name()
                .map_err(|e| package_error(format!("entry {index} has an invalid name: {e}")))?
                .into_owned();

            if raw_name.starts_with("__MACOSX/") || raw_name.ends_with(".DS_Store") {
                continue;
            }

            // `enclosed_name` would quietly turn "/etc/x" into "etc/x". An
            // absolute path in a package is a sign of tampering, so refuse it.
            if raw_name.starts_with('/') || raw_name.starts_with('\\') || raw_name.contains(':') {
                return Err(package_error(format!("unsafe path in zip: '{raw_name}'")));
            }

            let Some(enclosed) = file.enclosed_name() else {
                return Err(package_error(format!("unsafe path in zip: '{raw_name}'")));
            };

            // Anything outside the wrapper folder is not part of the extension.
            let Ok(relative) = enclosed.strip_prefix(&self.prefix) else {
                continue;
            };

            if relative.as_os_str().is_empty() {
                continue;
            }

            if file
                .unix_mode()
                .is_some_and(|mode| mode & 0o170000 == 0o120000)
            {
                return Err(package_error(format!(
                    "symlinks are not allowed: '{raw_name}'"
                )));
            }

            let target = dest.join(relative);

            if file.is_dir() {
                fs::create_dir_all(&target)?;
                continue;
            }

            if let Some(parent) = target.parent() {
                fs::create_dir_all(parent)?;
            }

            // `create_new` fails if the path exists, which rejects duplicate
            // entries instead of silently overwriting.
            let mut output = File::create_new(&target)
                .map_err(|e| package_error(format!("cannot create '{raw_name}': {e}")))?;

            let written = io::copy(&mut (&mut file).take(MAX_FILE_BYTES + 1), &mut output)?;

            if written > MAX_FILE_BYTES {
                return Err(package_error(format!(
                    "'{raw_name}' is larger than {} MiB",
                    MAX_FILE_BYTES / 1024 / 1024
                )));
            }

            total += written;

            if total > MAX_TOTAL_BYTES {
                return Err(package_error(format!(
                    "the extension is larger than {} MiB when extracted",
                    MAX_TOTAL_BYTES / 1024 / 1024
                )));
            }
        }

        Ok(())
    }
}

fn find_prefix(archive: &ZipArchive<Cursor<Vec<u8>>>) -> Result<String> {
    let names = archive
        .file_names()
        .map(|name| name.map(|name| name.into_owned()))
        .collect::<std::result::Result<Vec<String>, _>>()
        .map_err(|e| package_error(format!("the zip has an invalid entry name: {e}")))?;

    if names.iter().any(|name| name == "manifest.json") {
        return Ok(String::new());
    }

    let folders: BTreeSet<&str> = names
        .iter()
        .filter_map(|name| name.strip_suffix("/manifest.json"))
        .filter(|folder| !folder.contains('/') && *folder != "__MACOSX")
        .collect();

    let mut folders = folders.into_iter();

    match (folders.next(), folders.next()) {
        (Some(folder), None) => Ok(format!("{folder}/")),
        (None, _) => Err(package_error(
            "manifest.json not found (it must be at the top level of the zip, \
             or inside a single folder)",
        )),
        _ => Err(package_error(
            "more than one folder contains a manifest.json",
        )),
    }
}

#[cfg(test)]
mod tests {
    use std::io::Write;

    use zip::write::SimpleFileOptions;
    use zip::{CompressionMethod, ZipWriter};

    use super::*;

    const MANIFEST: &str = r#"{"id":"site","name":"Site","version":"1.0.0","api_version":1,
        "content_types":["anime"],"capabilities":["search"]}"#;

    fn build(entries: &[(&str, &[u8])], method: CompressionMethod) -> Vec<u8> {
        let mut writer = ZipWriter::new(Cursor::new(Vec::new()));
        let options = SimpleFileOptions::default().compression_method(method);

        for (name, data) in entries {
            writer.start_file(*name, options).unwrap();
            writer.write_all(data).unwrap();
        }

        writer.finish().unwrap().into_inner()
    }

    fn stored(entries: &[(&str, &[u8])]) -> Vec<u8> {
        build(entries, CompressionMethod::Stored)
    }

    fn extract(bytes: Vec<u8>) -> Result<tempfile::TempDir> {
        let dir = tempfile::tempdir().unwrap();
        Package::open(bytes)?.extract_to(&dir.path().join("out"))?;
        Ok(dir)
    }

    #[test]
    fn reads_manifest_at_top_level_or_in_one_folder() {
        let flat = stored(&[("manifest.json", MANIFEST.as_bytes()), ("index.js", b"")]);
        assert_eq!(Package::open(flat).unwrap().manifest().unwrap().id, "site");

        let nested = stored(&[
            ("site/manifest.json", MANIFEST.as_bytes()),
            ("site/index.js", b""),
            ("__MACOSX/site/._manifest.json", b"junk"),
        ]);
        assert_eq!(
            Package::open(nested).unwrap().manifest().unwrap().id,
            "site"
        );
    }

    #[test]
    fn rejects_missing_or_ambiguous_manifests() {
        assert!(Package::open(stored(&[("index.js", b"")])).is_err());

        let two = stored(&[("a/manifest.json", b"{}"), ("b/manifest.json", b"{}")]);
        assert!(Package::open(two).is_err());

        assert!(Package::open(b"not a zip".to_vec()).is_err());

        let bad = stored(&[("manifest.json", b"{ nope")]);
        assert!(Package::open(bad).unwrap().manifest().is_err());
    }

    #[test]
    fn extracts_nested_packages_without_the_wrapper_folder() {
        let bytes = stored(&[
            ("site/manifest.json", MANIFEST.as_bytes()),
            ("site/index.js", b"export default {};"),
            ("site/lib/util.js", b"// helper"),
            ("__MACOSX/site/._index.js", b"junk"),
            ("README.txt", b"outside the wrapper"),
        ]);

        let dir = extract(bytes).unwrap();
        let out = dir.path().join("out");

        assert!(out.join("manifest.json").is_file());
        assert_eq!(
            fs::read_to_string(out.join("index.js")).unwrap(),
            "export default {};"
        );
        assert!(out.join("lib/util.js").is_file());
        assert!(!out.join("__MACOSX").exists());
        assert!(!out.join("README.txt").exists());
    }

    #[test]
    fn rejects_zip_slip_paths() {
        for name in ["../evil.js", "a/../../evil.js", "/etc/evil.js"] {
            let bytes = stored(&[("manifest.json", MANIFEST.as_bytes()), (name, b"x")]);
            let dir = tempfile::tempdir().unwrap();

            let result =
                Package::open(bytes).and_then(|mut p| p.extract_to(&dir.path().join("out")));

            assert!(matches!(result, Err(Error::Package(_))), "{name}");
            assert!(!dir.path().join("evil.js").exists());
            assert!(!dir.path().parent().unwrap().join("evil.js").exists());
        }
    }

    #[test]
    fn rejects_symlinks() {
        let mut writer = ZipWriter::new(Cursor::new(Vec::new()));
        let options = SimpleFileOptions::default();

        writer.start_file("manifest.json", options).unwrap();
        writer.write_all(MANIFEST.as_bytes()).unwrap();
        writer
            .add_symlink("link.js", "/etc/passwd", options)
            .unwrap();

        let bytes = writer.finish().unwrap().into_inner();

        assert!(matches!(extract(bytes), Err(Error::Package(_))));
    }

    #[test]
    fn rejects_zip_bombs_and_oversized_archives() {
        // 5 MiB of zeros deflates to a few KiB, so the zip itself is tiny.
        let zeros = vec![0u8; 5 * 1024 * 1024];
        let bomb = build(
            &[("manifest.json", MANIFEST.as_bytes()), ("big.bin", &zeros)],
            CompressionMethod::Deflated,
        );
        assert!(bomb.len() < 100 * 1024);
        assert!(matches!(extract(bomb), Err(Error::Package(_))));

        // Many files that each pass but together exceed the total.
        let chunk = vec![1u8; 3 * 1024 * 1024];
        let names: Vec<String> = (0..6).map(|i| format!("f{i}.bin")).collect();
        let mut entries: Vec<(&str, &[u8])> = vec![("manifest.json", MANIFEST.as_bytes())];
        entries.extend(names.iter().map(|n| (n.as_str(), chunk.as_slice())));
        assert!(matches!(
            extract(build(&entries, CompressionMethod::Deflated)),
            Err(Error::Package(_))
        ));

        let names: Vec<String> = (0..300).map(|i| format!("f{i}.txt")).collect();
        let entries: Vec<(&str, &[u8])> = names.iter().map(|n| (n.as_str(), &b"x"[..])).collect();
        assert!(Package::open(stored(&entries)).is_err());
    }
}
