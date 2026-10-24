import 'dart:typed_data';

import 'javascript_runtime.dart';
import 'models.dart';
import 'plugin_archive.dart';
import 'plugin_executor.dart';
import 'plugin_repository.dart';
import 'plugin_validator.dart';

/// Orchestrates install, discovery and execution. All failures surface as
/// [PluginException]; callers never see raw engine errors.
///
/// Features are exposed as one typed method per [PluginCapability]. Ask the
/// manifest what a plugin supports (`manifest.supports(...)`) to decide what
/// to show; calling a method for a capability the plugin did not declare
/// throws `capabilityUnsupported` without running any plugin code.
class PluginManager {
  PluginManager({
    required this.repository,
    required this.executor,
    this.validator = const PluginValidator(),
    this.archiveReader = const PluginArchiveReader(),
    this.limits = const RuntimeLimits(),
    this.onPluginLog,
  });

  static const String exampleAssetDir = 'assets/plugins/example_catalog';
  static const int maxQueryLength = 200;

  final PluginRepository repository;
  final PluginExecutor executor;
  final PluginValidator validator;
  final PluginArchiveReader archiveReader;
  final RuntimeLimits limits;
  final void Function(String pluginId, String message)? onPluginLog;

  /// Explicit install step: copies the bundled example into private storage.
  Future<PluginManifest> installExamplePlugin() =>
      repository.installFromAssets(exampleAssetDir);

  /// Step 1 of importing a zip: parse and validate it in memory without
  /// installing. Throws [PluginException] for anything wrong with the archive.
  PluginPackage inspectArchive(Uint8List zipBytes) =>
      archiveReader.read(zipBytes);

  Future<bool> isInstalled(String pluginId) => repository.isInstalled(pluginId);

  /// Step 2: install an inspected package into private storage. Throws
  /// `alreadyInstalled` unless [overwrite] is true.
  Future<PluginManifest> installPackage(
    PluginPackage package, {
    bool overwrite = false,
  }) =>
      repository.installPackage(package, overwrite: overwrite);

  Future<List<InstalledPlugin>> discoverPlugins() => repository.discover();

  Future<void> uninstall(String pluginId) => repository.uninstall(pluginId);

  // ------------------------------------------------------------ capabilities

  /// `catalog`: a plain list of items, no paging.
  Future<List<CatalogItem>> getCatalog(PluginManifest manifest) async =>
      validator.validateCatalog(
        await _call(manifest, PluginCapability.catalog, null),
      );

  /// `search`. [page] starts at 1.
  Future<PluginPage<CatalogItem>> search(
    PluginManifest manifest,
    String query, {
    int page = 1,
  }) async {
    final q = query.trim();
    if (q.isEmpty) throw ArgumentError.value(query, 'query', 'must not be empty');
    return _page(
      manifest,
      PluginCapability.search,
      {
        'query': q.length > maxQueryLength ? q.substring(0, maxQueryLength) : q,
        'page': _page1(page),
      },
    );
  }

  /// `trending`. [page] starts at 1.
  Future<PluginPage<CatalogItem>> trending(
    PluginManifest manifest, {
    int page = 1,
  }) =>
      _page(manifest, PluginCapability.trending, {'page': _page1(page)});

  /// `ongoing`. [page] starts at 1.
  Future<PluginPage<CatalogItem>> ongoing(
    PluginManifest manifest, {
    int page = 1,
  }) =>
      _page(manifest, PluginCapability.ongoing, {'page': _page1(page)});

  /// `completed`. [page] starts at 1.
  Future<PluginPage<CatalogItem>> completed(
    PluginManifest manifest, {
    int page = 1,
  }) =>
      _page(manifest, PluginCapability.completed, {'page': _page1(page)});

  /// Runs whichever list capability [capability] is (catalog, trending,
  /// ongoing, completed). Lets a UI build its tabs from
  /// `manifest.browseCapabilities` without a switch of its own.
  Future<PluginPage<CatalogItem>> browse(
    PluginManifest manifest,
    PluginCapability capability, {
    int page = 1,
  }) async {
    switch (capability) {
      case PluginCapability.catalog:
        return PluginPage(items: await getCatalog(manifest));
      case PluginCapability.trending:
        return trending(manifest, page: page);
      case PluginCapability.ongoing:
        return ongoing(manifest, page: page);
      case PluginCapability.completed:
        return completed(manifest, page: page);
      default:
        throw ArgumentError.value(capability, 'capability', 'is not a list');
    }
  }

  /// `detail`.
  Future<ItemDetail> detail(PluginManifest manifest, String id) async =>
      validator.validateDetail(
        await _call(manifest, PluginCapability.detail, {'id': id}),
      );

  /// `streams`: the ways to watch one episode ([episodeId] comes from
  /// [PluginEpisode.id], or [CatalogItem.id] for single-video items).
  Future<List<StreamSource>> streams(
    PluginManifest manifest,
    String episodeId,
  ) async =>
      validator.validateStreams(
        await _call(manifest, PluginCapability.streams, {'id': episodeId}),
      );

  /// `resolve`: turns a [StreamSource] into a playable stream. If the plugin
  /// does not declare `resolve`, a source that already has a [StreamSource.url]
  /// is used as-is.
  Future<ResolvedStream> resolve(
    PluginManifest manifest,
    StreamSource source,
  ) async {
    if (!manifest.supports(PluginCapability.resolve) && source.url != null) {
      return ResolvedStream(url: source.url!);
    }
    return validator.validateResolved(
      await _call(
        manifest,
        PluginCapability.resolve,
        {'source': source.toJson()},
      ),
    );
  }

  // ---------------------------------------------------------------- internal

  int _page1(int page) => page < 1 ? 1 : page;

  Future<PluginPage<CatalogItem>> _page(
    PluginManifest manifest,
    PluginCapability capability,
    Object? args,
  ) async =>
      validator.validatePage(
        await _call(manifest, capability, args),
        capability.function,
      );

  /// The single gate for running plugin code: checks the declared capability,
  /// runs the matching function and relays the plugin's logs.
  Future<Object?> _call(
    PluginManifest manifest,
    PluginCapability capability,
    Object? args,
  ) async {
    if (!manifest.supports(capability)) {
      throw PluginException(
        PluginErrorCode.capabilityUnsupported,
        '"${manifest.name}" does not support "${capability.key}".',
      );
    }
    final source = await repository.readEntrySource(manifest);
    final outcome = await executor.run(
      PluginRunRequest(
        pluginId: manifest.id,
        source: source,
        function: capability.function,
        args: args,
        limits: limits,
      ),
    );
    for (final line in outcome.logs) {
      onPluginLog?.call(manifest.id, line);
    }
    return outcome.json;
  }
}
