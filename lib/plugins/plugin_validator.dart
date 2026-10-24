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
  static const int maxEpisodes = 2000;
  static const int maxStreamSources = 50;
  static const int maxGenres = 50;
  static const int maxStreamHeaders = 16;
  static const int maxExtraBytes = 4 * 1024;

  static final RegExp _idPattern = RegExp(r'^[a-z0-9]+(?:[._-][a-z0-9]+)*$');
  static final RegExp _versionPattern = RegExp(r'^\d+\.\d+\.\d+$');
  static final RegExp _entryPattern = RegExp(r'^[A-Za-z0-9][A-Za-z0-9_.-]*\.js$');
  static final RegExp _headerName = RegExp(r"^[!#$%&'*+\-.^_`|~0-9A-Za-z]+$");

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
      capabilities: parseCapabilities(map['capabilities']),
    );
  }

  /// Parses the manifest's `capabilities` list.
  ///
  /// * absent -> `{catalog}` (plugins written before capabilities existed);
  /// * unknown names are ignored, so a plugin written for a newer app still
  ///   loads and simply offers fewer features here;
  /// * `resolve` is only reachable through `streams`, so it requires it.
  Set<PluginCapability> parseCapabilities(Object? raw) {
    if (raw == null) return const {PluginCapability.catalog};
    if (raw is! List || raw.length > 32) {
      throw const PluginException(
        PluginErrorCode.invalidManifest,
        'Manifest field "capabilities" must be a list of at most 32 names.',
      );
    }
    final result = <PluginCapability>{};
    for (final name in raw) {
      if (name is! String) {
        throw const PluginException(
          PluginErrorCode.invalidManifest,
          'Manifest field "capabilities" must contain only strings.',
        );
      }
      final capability = PluginCapability.byKey[name];
      if (capability != null) result.add(capability);
    }
    if (result.isEmpty) {
      throw PluginException(
        PluginErrorCode.invalidManifest,
        'Manifest "capabilities" must include at least one of: '
        '${PluginCapability.byKey.keys.join(', ')}.',
      );
    }
    if (result.contains(PluginCapability.resolve) &&
        !result.contains(PluginCapability.streams)) {
      throw const PluginException(
        PluginErrorCode.invalidManifest,
        'Capability "resolve" requires "streams".',
      );
    }
    return result;
  }

  // ------------------------------------------------------- plugin responses

  /// Validates the decoded JSON returned by `getCatalog()`.
  List<CatalogItem> validateCatalog(Object? raw) {
    if (raw is! List) {
      throw PluginException(
        PluginErrorCode.invalidResponse,
        'getCatalog() must return an array (got ${raw.runtimeType}).',
      );
    }
    return _items(raw, 'getCatalog');
  }

  /// Validates a paginated list. Plugins may return `{ items, hasNext }` or
  /// just an array (meaning there is no next page).
  PluginPage<CatalogItem> validatePage(Object? raw, String function) {
    final List<Object?> list;
    var hasNext = false;
    if (raw is List) {
      list = raw;
    } else if (raw is Map) {
      final items = raw['items'];
      if (items is! List) {
        throw _bad('$function() must return { items: [...] }.');
      }
      final next = raw['hasNext'];
      if (next != null && next is! bool) {
        throw _bad('$function(): "hasNext" must be a boolean.');
      }
      list = items;
      hasNext = next == true;
    } else {
      throw _bad(
        '$function() must return an array or { items, hasNext } '
        '(got ${raw.runtimeType}).',
      );
    }
    return PluginPage(items: _items(list, function), hasNext: hasNext);
  }

  ItemDetail validateDetail(Object? raw) {
    if (raw is! Map) {
      throw _bad('getDetail() must return an object (got ${raw.runtimeType}).');
    }
    final item = _item(raw, 'Detail');

    final genres = <String>[];
    final rawGenres = raw['genres'];
    if (rawGenres != null) {
      if (rawGenres is! List || rawGenres.length > maxGenres) {
        throw _bad('Detail: "genres" must be an array of at most $maxGenres.');
      }
      for (final g in rawGenres) {
        if (g is! String || g.isEmpty || g.length > 50) {
          throw _bad('Detail: every genre must be a string of 1-50 chars.');
        }
        genres.add(g);
      }
    }

    final episodes = <PluginEpisode>[];
    final rawEpisodes = raw['episodes'];
    if (rawEpisodes != null) {
      if (rawEpisodes is! List || rawEpisodes.length > maxEpisodes) {
        throw _bad('Detail: "episodes" must be an array of at most '
            '$maxEpisodes.');
      }
      for (var i = 0; i < rawEpisodes.length; i++) {
        final e = rawEpisodes[i];
        if (e is! Map) throw _bad('Episode #$i is not an object.');
        episodes.add(PluginEpisode(
          id: _requiredString(e, 'id', 128, 'Episode #$i'),
          title: _requiredString(e, 'title', 200, 'Episode #$i'),
        ));
      }
    }

    return ItemDetail(
      item: item,
      genres: genres,
      status: _optionalString(raw, 'status', 50, 'Detail'),
      episodes: episodes,
    );
  }

  List<StreamSource> validateStreams(Object? raw) {
    if (raw is! List) {
      throw _bad('getStreams() must return an array (got ${raw.runtimeType}).');
    }
    if (raw.length > maxStreamSources) {
      throw _bad('getStreams() returned ${raw.length} sources; the limit is '
          '$maxStreamSources.');
    }
    final sources = <StreamSource>[];
    for (var i = 0; i < raw.length; i++) {
      final e = raw[i];
      final where = 'Stream source #$i';
      if (e is! Map) throw _bad('$where is not an object.');
      final extra = e['extra'];
      if (extra != null && jsonEncode(extra).length > maxExtraBytes) {
        throw _bad('$where: "extra" is larger than ${maxExtraBytes ~/ 1024} KiB.');
      }
      sources.add(StreamSource(
        id: _requiredString(e, 'id', 128, where),
        label: _requiredString(e, 'label', 100, where),
        url: _optionalUrl(e, 'url', where),
        extra: extra,
      ));
    }
    return sources;
  }

  ResolvedStream validateResolved(Object? raw) {
    if (raw is! Map) {
      throw _bad(
        'resolveStream() must return an object (got ${raw.runtimeType}).',
      );
    }
    const where = 'Resolved stream';
    final url = _optionalUrl(raw, 'url', where);
    if (url == null) throw _bad('$where is missing an http(s) "url".');

    final headers = <String, String>{};
    final rawHeaders = raw['headers'];
    if (rawHeaders != null) {
      if (rawHeaders is! Map || rawHeaders.length > maxStreamHeaders) {
        throw _bad('$where: "headers" must be an object with at most '
            '$maxStreamHeaders entries.');
      }
      rawHeaders.forEach((name, value) {
        if (name is! String ||
            name.length > 100 ||
            !_headerName.hasMatch(name) ||
            value is! String ||
            value.length > 2000 ||
            value.contains(RegExp(r'[\r\n\u0000]'))) {
          throw _bad('$where: invalid header "$name".');
        }
        headers[name] = value;
      });
    }
    return ResolvedStream(
      url: url,
      type: _optionalString(raw, 'type', 16, where),
      headers: headers,
    );
  }

  // ----------------------------------------------------------------- helpers

  PluginException _bad(String message) =>
      PluginException(PluginErrorCode.invalidResponse, message);

  List<CatalogItem> _items(List<Object?> raw, String function) {
    if (raw.length > maxCatalogItems) {
      throw _bad('$function() returned ${raw.length} items; the limit is '
          '$maxCatalogItems.');
    }
    final items = <CatalogItem>[];
    for (var i = 0; i < raw.length; i++) {
      final e = raw[i];
      if (e is! Map) throw _bad('Catalog item #$i is not an object.');
      items.add(_item(e, 'Catalog item #$i'));
    }
    return items;
  }

  /// Parses id, title, description and coverUrl; [where] prefixes errors.
  CatalogItem _item(Map<dynamic, dynamic> e, String where) {
    final id = _optionalString(e, 'id', 128, where);
    final title = _optionalString(e, 'title', 200, where);
    if (id == null || id.trim().isEmpty) {
      throw _bad('$where is missing a string "id".');
    }
    if (title == null || title.trim().isEmpty) {
      throw _bad('$where is missing a string "title".');
    }
    final cover = _optionalUrl(e, 'coverUrl', where);
    return CatalogItem(
      id: id,
      title: title,
      description: _optionalString(e, 'description', 2000, where),
      coverUrl: cover,
    );
  }

  String? _optionalString(
    Map<dynamic, dynamic> e,
    String key,
    int maxLength,
    String where,
  ) {
    final v = e[key];
    if (v == null) return null;
    if (v is! String) {
      throw _bad('$where: "$key" must be a string or null.');
    }
    if (v.length > maxLength) {
      throw _bad('$where: "$key" is too long.');
    }
    return v;
  }

  String _requiredString(
    Map<dynamic, dynamic> e,
    String key,
    int maxLength,
    String where,
  ) {
    final v = _optionalString(e, key, maxLength, where);
    if (v == null || v.trim().isEmpty) {
      throw _bad('$where is missing a string "$key".');
    }
    return v;
  }

  /// An optional http(s) URL; empty strings count as absent.
  String? _optionalUrl(Map<dynamic, dynamic> e, String key, String where) {
    final v = _optionalString(e, key, 2048, where);
    if (v == null || v.isEmpty) return null;
    final uri = Uri.tryParse(v);
    if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https')) {
      throw _bad('$where: "$key" must be an http(s) URL.');
    }
    return v;
  }
}
