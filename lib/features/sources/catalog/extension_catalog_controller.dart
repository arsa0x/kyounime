import 'package:kyounime/core/extensions/extension_service.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:signals/signals.dart';

import 'extension_catalog_gateway.dart';

/// UI state and actions for browsing and installing catalog extensions.
final class ExtensionCatalogController {
  ExtensionCatalogController({ExtensionCatalogGateway? gateway})
    : _gateway =
          gateway ?? ExtensionServiceCatalogGateway(ExtensionService.instance);

  final ExtensionCatalogGateway _gateway;

  final Signal<List<rust.CatalogExtension>> extensions = signal([]);

  /// Catalog entries the core ignored because they were malformed or too new.
  final Signal<int> skipped = signal(0);
  final Signal<bool> isLoading = signal(false);

  /// Id of the extension being installed or updated, if any.
  final Signal<String?> installingId = signal(null);
  final Signal<Object?> error = signal(null);
  final Signal<String?> notice = signal(null);

  /// True once any install changed what is installed, so the caller can
  /// refresh its own list.
  bool changedInstalled = false;

  Future<void>? _loadTask;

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
      final listing = await _gateway.fetchCatalog();
      extensions.value = List.unmodifiable(listing.extensions);
      skipped.value = listing.skipped;
    } catch (cause) {
      error.value = cause;
    } finally {
      isLoading.value = false;
      _loadTask = null;
    }
  }

  /// Installs or updates [entry]. Errors are exposed through [error].
  Future<rust.InstallResult?> install(rust.CatalogExtension entry) async {
    if (installingId.value != null) return null;

    installingId.value = entry.id;
    error.value = null;
    notice.value = null;

    try {
      final result = await _gateway.install(entry.id);
      changedInstalled = true;

      final previous = result.previousVersion;
      notice.value = previous == null
          ? 'Installed ${result.extension_.name} ${result.extension_.version}.'
          : 'Updated ${result.extension_.name} from $previous '
                'to ${result.extension_.version}.';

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
