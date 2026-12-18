import 'dart:convert';

import 'package:kyounime/core/extensions/extension_service.dart';

import 'extension_repository.dart';

abstract interface class ExtensionRepositoryGateway {
  Future<List<ExtensionRepository>> load();
  Future<List<ExtensionRepository>> add({required String name, required String url});
  Future<List<ExtensionRepository>> remove(String url);
  Future<Map<String, String>> loadOrigins();
  Future<void> setOrigin(String extensionId, String repositoryUrl);
  Future<void> removeOrigin(String extensionId);
}

/// Persists the repositories used by the extension catalog.
final class ExtensionRepositoryStore implements ExtensionRepositoryGateway {
  ExtensionRepositoryStore(this._service);

  static const _preferenceKey = 'extensions.catalog_repositories';
  static const _originsKey = 'extensions.catalog_origins';

  final ExtensionService _service;

  Future<List<ExtensionRepository>> load() async {
    final stored = await _service.getPreference(_preferenceKey);
    if (stored == null || stored.isEmpty) {
      return [
        ExtensionRepository(
          name: 'Official',
          url: ExtensionRepository.normalizeUrl(_service.defaultCatalogUrl()),
        ),
      ];
    }

    try {
      final repositories = ExtensionRepository.decodeList(stored);
      final officialUrl = ExtensionRepository.normalizeUrl(
        _service.defaultCatalogUrl(),
      );
      if (repositories.any((repository) => repository.url == officialUrl)) {
        return [
          repositories.firstWhere((repository) => repository.url == officialUrl),
          ...repositories.where((repository) => repository.url != officialUrl),
        ];
      }
      return [
        ExtensionRepository(name: 'Official', url: officialUrl),
        ...repositories,
      ];
    } on FormatException {
      final official = ExtensionRepository(
        name: 'Official',
        url: ExtensionRepository.normalizeUrl(_service.defaultCatalogUrl()),
      );
      await save([official]);
      return [official];
    }
  }

  Future<void> save(List<ExtensionRepository> repositories) async {
    final officialUrl = ExtensionRepository.normalizeUrl(
      _service.defaultCatalogUrl(),
    );
    final normalized = <ExtensionRepository>[];
    final seen = <String>{};
    for (final repository in repositories) {
      final url = ExtensionRepository.normalizeUrl(repository.url);
      if (!seen.add(url)) continue;
      normalized.add(
        ExtensionRepository(
          name: url == officialUrl ? 'Official' : repository.name.trim(),
          url: url,
        ),
      );
    }
    if (!seen.contains(officialUrl)) {
      normalized.insert(
        0,
        ExtensionRepository(name: 'Official', url: officialUrl),
      );
    } else {
      final official = normalized.firstWhere((repository) => repository.url == officialUrl);
      normalized
        ..removeWhere((repository) => repository.url == officialUrl)
        ..insert(0, official);
    }
    if (normalized.length > 10) {
      throw ArgumentError('A maximum of 10 catalog repositories is supported.');
    }
    await _service.setPreference(
      _preferenceKey,
      ExtensionRepository.encodeList(normalized),
    );
  }

  Future<Map<String, String>> loadOrigins() async {
    final stored = await _service.getPreference(_originsKey);
    if (stored == null || stored.isEmpty) return const {};
    try {
      final decoded = jsonDecode(stored);
      if (decoded is! Map) return const {};
      return Map.unmodifiable({
        for (final entry in decoded.entries)
          if (entry.key is String && entry.value is String)
            entry.key as String: entry.value as String,
      });
    } on FormatException {
      await _service.setPreference(_originsKey, '{}');
      return const {};
    }
  }

  Future<void> setOrigin(String extensionId, String repositoryUrl) async {
    final origins = Map<String, String>.of(await loadOrigins());
    origins[extensionId] = ExtensionRepository.normalizeUrl(repositoryUrl);
    await _service.setPreference(_originsKey, jsonEncode(origins));
  }

  Future<void> removeOrigin(String extensionId) async {
    final origins = Map<String, String>.of(await loadOrigins());
    if (origins.remove(extensionId) == null) return;
    await _service.setPreference(_originsKey, jsonEncode(origins));
  }

  Future<List<ExtensionRepository>> add({
    required String name,
    required String url,
  }) async {
    if (name.trim().isEmpty) throw ArgumentError('Repository name is required.');
    final repositories = await load();
    final normalizedUrl = ExtensionRepository.normalizeUrl(url);
    if (repositories.any((repository) => repository.url == normalizedUrl)) {
      throw StateError('This repository is already added.');
    }
    if (repositories.length >= 10) {
      throw StateError('A maximum of 10 catalog repositories is supported.');
    }
    final updated = [
      ...repositories,
      ExtensionRepository(name: name.trim(), url: normalizedUrl),
    ];
    await save(updated);
    return List.unmodifiable(updated);
  }

  Future<List<ExtensionRepository>> remove(String url) async {
    final officialUrl = ExtensionRepository.normalizeUrl(
      _service.defaultCatalogUrl(),
    );
    final normalizedUrl = ExtensionRepository.normalizeUrl(url);
    if (normalizedUrl == officialUrl) {
      throw StateError('The official repository cannot be removed.');
    }
    final repositories = await load();
    final updated = repositories
        .where((repository) => repository.url != normalizedUrl)
        .toList();
    await save(updated);
    return List.unmodifiable(updated);
  }
}
