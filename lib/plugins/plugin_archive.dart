import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'models.dart';
import 'plugin_validator.dart';

/// A plugin read out of a zip and fully validated, ready to be installed.
class PluginPackage {
  const PluginPackage({
    required this.manifest,
    required this.manifestText,
    required this.entrySource,
  });

  final PluginManifest manifest;
  final String manifestText;
  final String entrySource;
}

/// Reads and validates a plugin zip entirely in memory. Nothing is written to
/// disk here, and only `manifest.json` and the manifest's entry file are ever
/// decompressed, so other contents of the archive are never extracted.
///
/// Accepted layouts: files at the zip root, or everything inside a single
/// top-level folder (what most zip tools produce when zipping a folder).
///
/// Defences (the archive is untrusted input):
/// * total archive size, entry count and per-file size limits;
/// * the whole archive is rejected if ANY entry name is unsafe (absolute, `..`
///   segment, drive letter, NUL, backslash tricks) or is a symbolic link;
/// * declared sizes are checked before decompression, and the decoder bounds
///   its output by the declared size (confirmed in archive 4.6.0 source), with
///   a second check on the actual decoded length.
class PluginArchiveReader {
  const PluginArchiveReader({this.validator = const PluginValidator()});

  final PluginValidator validator;

  static const int maxArchiveBytes = 5 * 1024 * 1024;
  static const int maxEntries = 200;
  static const int maxEntryBytes = 1024 * 1024;
  static const int maxManifestBytes = PluginValidator.maxManifestBytes;
  static const String manifestName = 'manifest.json';

  PluginPackage read(Uint8List bytes) {
    if (bytes.isEmpty) {
      throw _bad('The file is empty.');
    }
    if (bytes.length > maxArchiveBytes) {
      throw _bad(
        'The zip is larger than ${maxArchiveBytes ~/ (1024 * 1024)} MiB.',
      );
    }

    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } catch (_) {
      throw _bad('The file is not a valid zip archive.');
    }
    if (archive.length > maxEntries) {
      throw _bad('The zip has more than $maxEntries entries.');
    }

    final files = <String, ArchiveFile>{};
    for (final entry in archive) {
      final name = _normalize(entry.name);
      if (entry.isSymbolicLink) {
        throw _bad('The zip contains a symbolic link ("${entry.name}").');
      }
      if (_isJunk(name)) continue;
      if (entry.isFile) files[name] = entry;
    }

    final prefix = _findRoot(files.keys);
    final manifestFile = files['$prefix$manifestName'];
    if (manifestFile == null) {
      throw const PluginException(
        PluginErrorCode.manifestMissing,
        'manifest.json was not found in the zip (put it at the root or in a '
        'single top-level folder).',
      );
    }
    final manifestText = _readText(
      manifestFile,
      maxManifestBytes,
      PluginErrorCode.invalidManifest,
      'manifest.json',
    );
    final manifest = validator.parseManifest(manifestText);

    final entryFile = files['$prefix${manifest.entry}'];
    if (entryFile == null) {
      throw PluginException(
        PluginErrorCode.entryMissing,
        'Entry file "${manifest.entry}" listed in the manifest is not in the zip.',
      );
    }
    final source = _readText(
      entryFile,
      maxEntryBytes,
      PluginErrorCode.invalidArchive,
      manifest.entry,
    );

    return PluginPackage(
      manifest: manifest,
      manifestText: manifestText,
      entrySource: source,
    );
  }

  String _readText(
    ArchiveFile file,
    int maxBytes,
    PluginErrorCode errorCode,
    String label,
  ) {
    if (file.size > maxBytes) {
      throw PluginException(
        errorCode,
        '$label is too large (limit ${maxBytes ~/ 1024} KiB).',
      );
    }
    final Uint8List? data;
    try {
      data = file.readBytes();
    } catch (_) {
      throw PluginException(errorCode, '$label could not be decompressed.');
    }
    if (data == null || data.length > maxBytes) {
      throw PluginException(
        errorCode,
        '$label is empty, corrupt or too large.',
      );
    }
    try {
      return utf8.decode(data);
    } on FormatException {
      throw PluginException(errorCode, '$label is not valid UTF-8 text.');
    }
  }

  /// Returns the normalized name, or throws if the entry could escape the
  /// plugin directory.
  String _normalize(String raw) {
    if (raw.isEmpty || raw.contains('\u0000')) {
      throw _bad('The zip contains an invalid entry name.');
    }
    final name = raw.replaceAll('\\', '/');
    if (name.startsWith('/') || RegExp(r'^[A-Za-z]:').hasMatch(name)) {
      throw _bad('The zip contains an absolute path ("$raw").');
    }
    for (final segment in name.split('/')) {
      if (segment == '..') {
        throw _bad('The zip contains a path traversal entry ("$raw").');
      }
    }
    return name;
  }

  bool _isJunk(String name) {
    if (name.startsWith('__MACOSX/')) return true;
    final base = name.split('/').last;
    return base == '.DS_Store' || base.startsWith('._');
  }

  /// '' when manifest.json sits at the root; otherwise 'folder/' if every file
  /// lives under one common top-level folder; otherwise '' (so the manifest
  /// lookup fails with a clear message).
  String _findRoot(Iterable<String> names) {
    if (names.contains(manifestName)) return '';
    String? top;
    for (final n in names) {
      final i = n.indexOf('/');
      if (i <= 0) return '';
      final dir = n.substring(0, i);
      if (top != null && top != dir) return '';
      top = dir;
    }
    return top == null ? '' : '$top/';
  }

  PluginException _bad(String message) =>
      PluginException(PluginErrorCode.invalidArchive, message);
}
