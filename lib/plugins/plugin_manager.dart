import 'dart:typed_data';

import 'javascript_runtime.dart';
import 'models.dart';
import 'plugin_archive.dart';
import 'plugin_executor.dart';
import 'plugin_repository.dart';
import 'plugin_validator.dart';

/// Orchestrates install, discovery and execution. All failures surface as
/// [PluginException]; callers never see raw engine errors.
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

  /// Loads the plugin, runs `getCatalog()` in a fresh engine and returns
  /// validated items.
  Future<List<CatalogItem>> getCatalog(PluginManifest manifest) async {
    final source = await repository.readEntrySource(manifest);
    final outcome = await executor.runGetCatalog(
      PluginRunRequest(
        pluginId: manifest.id,
        source: source,
        limits: limits,
      ),
    );
    for (final line in outcome.logs) {
      onPluginLog?.call(manifest.id, line);
    }
    return validator.validateCatalog(outcome.json);
  }
}
