import 'package:kyounime/core/extensions/extension_service.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:signals/signals.dart';

import 'extension_catalog_gateway.dart';
import 'extension_repository.dart';
import 'extension_repository_store.dart';

final class ExtensionCatalogController {
  ExtensionCatalogController({
    ExtensionCatalogGateway? gateway,
    ExtensionRepositoryGateway? repositories,
  }) : _gateway = gateway ?? ExtensionServiceCatalogGateway(ExtensionService.instance),
       _repositories = repositories ?? ExtensionRepositoryStore(ExtensionService.instance);

  final ExtensionCatalogGateway _gateway;
  final ExtensionRepositoryGateway _repositories;
  final Signal<List<rust.CatalogExtension>> extensions = signal([]);
  final Signal<List<ExtensionRepository>> repositories = signal([]);
  final Signal<int> skipped = signal(0);
  final Signal<bool> isLoading = signal(false);
  final Signal<String?> installingId = signal(null);
  final Signal<Object?> error = signal(null);
  final Signal<String?> notice = signal(null);

  final Map<String, String> _repositoryUrlByExtensionId = {};
  final Map<String, int> _repositoryCountByExtensionId = {};
  final Map<String, String> _repositoryNameByUrl = {};
  final Map<String, List<(rust.CatalogExtension, ExtensionRepository)>>
      _availableByExtensionId = {};
  bool changedInstalled = false;
  Future<void>? _loadTask;

  String? repositoryNameFor(String id) {
    final url = _repositoryUrlByExtensionId[id];
    return url == null ? null : _repositoryNameByUrl[url];
  }

  int repositoryCountFor(String id) => _repositoryCountByExtensionId[id] ?? 1;

  bool isOfficialRepository(String url) =>
      ExtensionRepository.normalizeUrl(url) ==
      ExtensionRepository.normalizeUrl(ExtensionService.instance.defaultCatalogUrl());

  String? repositoryUrlFor(String id) => _repositoryUrlByExtensionId[id];

  List<ExtensionRepository> repositoriesFor(String id) => [
    for (final choice in _availableByExtensionId[id] ?? const []) choice.$2,
  ];

  void selectRepository(String id, String url) {
    final choices = _availableByExtensionId[id];
    if (choices == null) return;
    final index = choices.indexWhere((choice) => choice.$2.url == url);
    if (index < 0) return;
    _repositoryUrlByExtensionId[id] = url;
    extensions.value = List.unmodifiable([
      for (final entry in extensions.value)
        if (entry.id == id) choices[index].$1 else entry,
    ]);
  }

  Future<void> load() {
    final pending = _loadTask;
    if (pending != null) return pending;
    isLoading.value = true;
    error.value = null;
    final task = _load();
    _loadTask = task;
    return task;
  }

  Future<void> _load() async {
    try {
      final configured = await _repositories.load();
      final origins = await _repositories.loadOrigins();
      repositories.value = List.unmodifiable(configured);
      _repositoryNameByUrl
        ..clear()
        ..addEntries(configured.map((item) => MapEntry(item.url, item.name)));

      final candidates = <String, List<(rust.CatalogExtension, ExtensionRepository)>>{};
      var skippedCount = 0;
      final failures = <Object>[];
      for (final repository in configured) {
        try {
          final listing = await _gateway.fetchCatalog(catalogUrl: repository.url);
          skippedCount += listing.skipped;
          for (final entry in listing.extensions) {
            candidates.putIfAbsent(entry.id, () => []).add((entry, repository));
          }
        } catch (cause) {
          failures.add(cause);
        }
      }

      final selected = <rust.CatalogExtension>[];
      _availableByExtensionId
        ..clear()
        ..addAll(candidates);
      _repositoryUrlByExtensionId.clear();
      _repositoryCountByExtensionId.clear();
      for (final entry in candidates.entries) {
        final choices = entry.value;
        final preferredUrl = origins[entry.key];
        final preferredIndex = choices.indexWhere((choice) => choice.$2.url == preferredUrl);
        final choice = choices[preferredIndex < 0 ? 0 : preferredIndex];
        selected.add(choice.$1);
        _repositoryUrlByExtensionId[entry.key] = choice.$2.url;
        _repositoryCountByExtensionId[entry.key] = choices.length;
      }

      selected.sort((a, b) {
        final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
        return byName != 0 ? byName : a.id.compareTo(b.id);
      });
      extensions.value = List.unmodifiable(selected);
      skipped.value = skippedCount;
      if (failures.isNotEmpty) {
        error.value = failures.first;
        if (selected.isNotEmpty) {
          notice.value = '${failures.length} catalog repositories could not be loaded.';
        }
      }
    } catch (cause) {
      error.value = cause;
    } finally {
      isLoading.value = false;
      _loadTask = null;
    }
  }

  Future<void> addRepository({required String name, required String url}) async {
    error.value = null;
    notice.value = null;
    try {
      await _repositories.add(name: name, url: url);
      final pending = _loadTask;
      if (pending != null) await pending;
      await load();
      notice.value = 'Repository added.';
    } catch (cause) {
      error.value = cause;
    }
  }

  Future<void> removeRepository(String url) async {
    error.value = null;
    notice.value = null;
    try {
      await _repositories.remove(url);
      final pending = _loadTask;
      if (pending != null) await pending;
      await load();
      notice.value = 'Repository removed.';
    } catch (cause) {
      error.value = cause;
    }
  }

  Future<rust.InstallResult?> install(rust.CatalogExtension entry) async {
    if (installingId.value != null) return null;
    installingId.value = entry.id;
    error.value = null;
    notice.value = null;
    final repositoryUrl = _repositoryUrlByExtensionId[entry.id];
    try {
      final result = await _gateway.install(entry.id, catalogUrl: repositoryUrl);
      if (repositoryUrl != null) {
        await _repositories.setOrigin(entry.id, repositoryUrl);
      }
      changedInstalled = true;
      final previous = result.previousVersion;
      notice.value = previous == null
          ? 'Installed ${result.extension_.name} ${result.extension_.version}.'
          : 'Updated ${result.extension_.name} from $previous to ${result.extension_.version}.';
      _markInstalled(entry.id, result.extension_.version);
      return result;
    } catch (cause) {
      error.value = cause;
      return null;
    } finally {
      installingId.value = null;
    }
  }

  void _markInstalled(String id, String version) {
    extensions.value = List.unmodifiable([
      for (final item in extensions.value)
        if (item.id == id)
          rust.CatalogExtension(
            id: item.id,
            name: item.name,
            version: item.version,
            description: item.description,
            contentKinds: item.contentKinds,
            capabilities: item.capabilities,
            icon: item.icon,
            homepage: item.homepage,
            maintainers: item.maintainers,
            installedVersion: version,
            updateAvailable: false,
            compatible: item.compatible,
          )
        else
          item,
    ]);
  }
}
