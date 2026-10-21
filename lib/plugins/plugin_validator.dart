import 'dart:convert';

import 'models.dart';

/// Validates everything that crosses a trust boundary: the manifest, ids and
/// paths coming from disk, and the data returned by plugin code.
class PluginValidator {
  const PluginValidator();

  /// The only plugin API version this host understands.
  static const int supportedApiVersion = 1;

  static const int maxCatalogItems = 500;
  static const int maxManifestBytes = 16 * 1024;

  static final RegExp _idPattern = RegExp(r'^[a-z0-9]+(?:[._-][a-z0-9]+)*$');
  static final RegExp _versionPattern = RegExp(r'^\d+\.\d+\.\d+$');
  static final RegExp _entryPattern = RegExp(r'^[A-Za-z0-9][A-Za-z0-9_.-]*\.js$');

  /// Plugin IDs double as directory names, so they must be safe path segments.
  bool isValidPluginId(String id) =>
      id.length <= 64 && !id.contains('..') && _idPattern.hasMatch(id);

  void checkPluginId(String id) {
    if (!isValidPluginId(id)) {
      throw PluginException(
        PluginErrorCode.invalidPluginId,
        'Invalid plugin id "$id". Use lowercase letters, digits and . _ - '
        '(max 64 chars).',
      );
    }
  }

  /// The entry must be a plain file name in the plugin directory: no
  /// separators, no "..", no absolute paths.
  void checkEntryPath(String entry) {
    if (entry.contains('..') || !_entryPattern.hasMatch(entry)) {
      throw PluginException(
        PluginErrorCode.invalidEntryPath,
        'Invalid entry "$entry". It must be a file name ending in .js in the '
        'plugin root (no folders).',
      );
    }
  }

  PluginManifest parseManifest(String jsonText) {
    if (utf8.encode(jsonText).length > maxManifestBytes) {
      throw const PluginException(
        PluginErrorCode.invalidManifest,
        'manifest.json is too large.',
      );
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(jsonText);
    } on FormatException catch (e) {
      throw PluginException(
        PluginErrorCode.invalidManifest,
        'manifest.json is not valid JSON: ${e.message}',
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw const PluginException(
        PluginErrorCode.invalidManifest,
        'manifest.json must contain a JSON object.',
      );
    }
    return validateManifestMap(decoded);
  }

  PluginManifest validateManifestMap(Map<String, dynamic> map) {
    String requireString(String key, {int maxLength = 200}) {
      final v = map[key];
      if (v is! String || v.trim().isEmpty) {
        throw PluginException(
          PluginErrorCode.invalidManifest,
          'Manifest field "$key" is required and must be a non-empty string.',
        );
      }
      if (v.length > maxLength) {
        throw PluginException(
          PluginErrorCode.invalidManifest,
          'Manifest field "$key" is too long.',
        );
      }
      return v;
    }

    final id = requireString('id', maxLength: 64);
    checkPluginId(id);
    final name = requireString('name', maxLength: 80);
    final version = requireString('version', maxLength: 32);
    if (!_versionPattern.hasMatch(version)) {
      throw PluginException(
        PluginErrorCode.invalidManifest,
        'Manifest "version" must look like 1.2.3 (got "$version").',
      );
    }
    final apiVersion = map['apiVersion'];
    if (apiVersion is! int) {
      throw const PluginException(
        PluginErrorCode.invalidManifest,
        'Manifest field "apiVersion" is required and must be an integer.',
      );
    }
    if (apiVersion != supportedApiVersion) {
      throw PluginException(
        PluginErrorCode.unsupportedApiVersion,
        'Plugin targets API v$apiVersion; this app supports '
        'v$supportedApiVersion.',
      );
    }
    final entry = requireString('entry', maxLength: 100);
    checkEntryPath(entry);

    return PluginManifest(
      id: id,
      name: name,
      version: version,
      apiVersion: apiVersion,
      entry: entry,
    );
  }

  /// Validates the decoded JSON returned by `getCatalog()`.
  List<CatalogItem> validateCatalog(Object? raw) {
    if (raw is! List) {
      throw PluginException(
        PluginErrorCode.invalidResponse,
        'getCatalog() must return an array (got ${raw.runtimeType}).',
      );
    }
    if (raw.length > maxCatalogItems) {
      throw PluginException(
        PluginErrorCode.invalidResponse,
        'getCatalog() returned ${raw.length} items; the limit is '
        '$maxCatalogItems.',
      );
    }
    final items = <CatalogItem>[];
    for (var i = 0; i < raw.length; i++) {
      final e = raw[i];
      if (e is! Map) {
        throw PluginException(
          PluginErrorCode.invalidResponse,
          'Catalog item #$i is not an object.',
        );
      }
      String? optionalString(String key, int maxLength) {
        final v = e[key];
        if (v == null) return null;
        if (v is! String) {
          throw PluginException(
            PluginErrorCode.invalidResponse,
            'Catalog item #$i: "$key" must be a string or null.',
          );
        }
        if (v.length > maxLength) {
          throw PluginException(
            PluginErrorCode.invalidResponse,
            'Catalog item #$i: "$key" is too long.',
          );
        }
        return v;
      }

      final id = optionalString('id', 128);
      final title = optionalString('title', 200);
      if (id == null || id.trim().isEmpty) {
        throw PluginException(
          PluginErrorCode.invalidResponse,
          'Catalog item #$i is missing a string "id".',
        );
      }
      if (title == null || title.trim().isEmpty) {
        throw PluginException(
          PluginErrorCode.invalidResponse,
          'Catalog item #$i is missing a string "title".',
        );
      }
      final cover = optionalString('coverUrl', 2048);
      if (cover != null && cover.isNotEmpty) {
        final uri = Uri.tryParse(cover);
        if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https')) {
          throw PluginException(
            PluginErrorCode.invalidResponse,
            'Catalog item #$i: "coverUrl" must be an http(s) URL.',
          );
        }
      }
      items.add(CatalogItem(
        id: id,
        title: title,
        description: optionalString('description', 2000),
        coverUrl: (cover == null || cover.isEmpty) ? null : cover,
      ));
    }
    return items;
  }
}
