import 'dart:convert';
import '../models/catalog_item.dart';
import '../models/plugin_manifest.dart';

class PluginValidator {
  static final _idPattern = RegExp(r'^[a-z0-9][a-z0-9._-]{1,63}$');

  PluginManifest parseManifest(String source) {
    final dynamic decoded;
    try { decoded = jsonDecode(source); } on FormatException {
      throw const FormatException('manifest.json is not valid JSON.');
    }
    if (decoded is! Map<String, dynamic>) throw const FormatException('Manifest must be a JSON object.');
    final m = PluginManifest.fromJson(decoded);
    if (!_idPattern.hasMatch(m.id)) throw const FormatException('Invalid plugin ID.');
    if (m.name.trim().isEmpty || m.name.length > 100) throw const FormatException('Plugin name must contain 1–100 characters.');
    if (!RegExp(r'^\d+\.\d+\.\d+(?:[-+][0-9A-Za-z.-]+)?$').hasMatch(m.version)) throw const FormatException('Plugin version must be semantic versioning.');
    if (m.apiVersion != 1) throw FormatException('Unsupported plugin API version: ${m.apiVersion}.');
    if (m.entry != 'index.js') throw const FormatException('Only index.js is supported in this MVP.');
    return m;
  }

  List<CatalogItem> parseCatalog(dynamic value) {
    if (value is! List) throw const FormatException('getCatalog() must return an array.');
    if (value.length > 100) throw const FormatException('Catalogs may contain at most 100 items.');
    final items = <CatalogItem>[], ids = <String>{};
    for (final row in value) {
      if (row is! Map) throw const FormatException('Each catalog item must be an object.');
      final map = Map<String, dynamic>.from(row);
      final id = map['id'], title = map['title'], description = map['description'], poster = map['posterUrl'];
      if (id is! String || id.trim().isEmpty || id.length > 128) throw const FormatException('Invalid catalog item id.');
      if (!ids.add(id)) throw FormatException('Duplicate catalog item id: $id.');
      if (title is! String || title.trim().isEmpty || title.length > 200) throw const FormatException('Invalid catalog item title.');
      if (description != null && (description is! String || description.length > 2000)) throw const FormatException('Invalid catalog description.');
      if (poster != null) {
        final uri = poster is String ? Uri.tryParse(poster) : null;
        if (uri == null || !uri.hasAuthority || (uri.scheme != 'http' && uri.scheme != 'https')) throw const FormatException('posterUrl must be an HTTP(S) URL.');
      }
      try { items.add(CatalogItem.fromJson(map)); } on TypeError {
        throw const FormatException('Catalog item contains invalid field types.');
      }
    }
    return List.unmodifiable(items);
  }
}
