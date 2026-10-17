import '../models/catalog_item.dart';
import '../models/plugin_manifest.dart';
import 'javascript_runtime.dart';
import 'plugin_repository.dart';
import 'plugin_validator.dart';
import 'quickjs_runtime.dart';

class PluginManager {
  PluginManager({PluginRepository? repository, PluginValidator? validator, JavaScriptRuntime? runtime})
      : _repository = repository ?? PluginRepository(),
        _validator = validator ?? PluginValidator(),
        _runtime = runtime ?? QuickJSRuntime();

  final PluginRepository _repository;
  final PluginValidator _validator;
  final JavaScriptRuntime _runtime;

  Future<void> installExample() => _repository.installExample();

  Future<List<PluginManifest>> discover() async {
    final found = await _repository.discover();
    final valid = <PluginManifest>[];
    for (final item in found) {
      try {
        valid.add(_validator.parseManifest(await _repository.readManifest(item.id)));
      } on Object {
        // Keep one invalid manifest from blocking discovery of other plugins.
      }
    }
    return List.unmodifiable(valid);
  }

  Future<List<CatalogItem>> getCatalog(String pluginId) async {
    final manifest = _validator.parseManifest(await _repository.readManifest(pluginId));
    if (manifest.id != pluginId) throw const FormatException('Plugin ID does not match its installed directory.');
    final source = await _repository.readEntry(manifest);
    final data = await _runtime.getCatalog(source: source, pluginName: manifest.id);
    return _validator.parseCatalog(data);
  }
}
