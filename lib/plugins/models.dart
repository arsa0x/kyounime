/// Typed models and errors for the plugin system.
library;

enum PluginErrorCode {
  invalidManifest,
  invalidPluginId,
  invalidEntryPath,
  unsupportedApiVersion,
  manifestMissing,
  entryMissing,
  readFailed,
  assetMissing,
  scriptError,
  functionMissing,
  asyncNotSupported,
  invalidResponse,
  timeout,
  runtimeCrashed,
  invalidArchive,
  alreadyInstalled,
}

/// Every recoverable plugin failure is reported as one of these. The UI shows
/// [message]; nothing here should ever bring the app down.
class PluginException implements Exception {
  const PluginException(this.code, this.message);
  final PluginErrorCode code;
  final String message;

  @override
  String toString() => 'PluginException(${code.name}): $message';
}

class PluginManifest {
  const PluginManifest({
    required this.id,
    required this.name,
    required this.version,
    required this.apiVersion,
    required this.entry,
  });

  final String id;
  final String name;
  final String version;
  final int apiVersion;
  final String entry;
}

class CatalogItem {
  const CatalogItem({
    required this.id,
    required this.title,
    this.description,
    this.coverUrl,
  });

  final String id;
  final String title;
  final String? description;
  final String? coverUrl;

  @override
  bool operator ==(Object other) =>
      other is CatalogItem &&
      other.id == id &&
      other.title == title &&
      other.description == description &&
      other.coverUrl == coverUrl;

  @override
  int get hashCode => Object.hash(id, title, description, coverUrl);
}

/// An installed plugin as found on disk. [error] is set (and [manifest] null)
/// when the plugin directory could not be loaded, so the UI can show it.
class InstalledPlugin {
  const InstalledPlugin({
    required this.directoryName,
    this.manifest,
    this.error,
  });

  final String directoryName;
  final PluginManifest? manifest;
  final PluginException? error;

  bool get isValid => manifest != null;
}
