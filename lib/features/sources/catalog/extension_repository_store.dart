import 'package:kyounime/core/extensions/extension_service.dart';

import 'extension_repository.dart';

/// Persists the repositories used by the extension catalog.
final class ExtensionRepositoryStore {
  ExtensionRepositoryStore(this._service);

  static const _preferenceKey = 'extensions.catalog_repositories';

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
        return repositories;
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
    }
    if (normalized.length > 10) {
      throw ArgumentError('A maximum of 10 catalog repositories is supported.');
    }
    await _service.setPreference(
      _preferenceKey,
      ExtensionRepository.encodeList(normalized),
    );
  }

  Future<List<ExtensionRepository>> add({
    required String name,
    required String url,
  }) async {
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
