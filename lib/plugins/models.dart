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
  capabilityUnsupported,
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

/// What a plugin can do. This is the plugin-side version of a "contract": a
/// plugin declares the capabilities it supports in `manifest.json` and exports
/// one JavaScript function per capability. The app asks the manifest what is
/// supported and only offers (and only calls) those features.
///
/// Each function receives ONE argument, a plain object, and may be `async`:
///
/// | capability | function                | argument                | returns                     |
/// |------------|-------------------------|-------------------------|-----------------------------|
/// | catalog    | `getCatalog()`          | `null`                  | `[item]`                    |
/// | search     | `search(p)`             | `{ query, page }`       | `{ items, hasNext }`        |
/// | detail     | `getDetail(p)`          | `{ id }`                | detail object               |
/// | trending   | `getTrending(p)`        | `{ page }`              | `{ items, hasNext }`        |
/// | ongoing    | `getOngoing(p)`         | `{ page }`              | `{ items, hasNext }`        |
/// | completed  | `getCompleted(p)`       | `{ page }`              | `{ items, hasNext }`        |
/// | streams    | `getStreams(p)`         | `{ id }`                | `[stream source]`           |
/// | resolve    | `resolveStream(p)`      | `{ source }`            | resolved stream             |
///
/// `page` starts at 1. Downloading is deliberately NOT a plugin capability:
/// plugins only describe where media is; the host downloads it (a plugin that
/// supports `streams` is downloadable by the app).
enum PluginCapability {
  catalog('catalog', 'getCatalog'),
  search('search', 'search'),
  detail('detail', 'getDetail'),
  trending('trending', 'getTrending'),
  ongoing('ongoing', 'getOngoing'),
  completed('completed', 'getCompleted'),
  streams('streams', 'getStreams'),
  resolve('resolve', 'resolveStream');

  const PluginCapability(this.key, this.function);

  /// The name used in `manifest.json`.
  final String key;

  /// The function a plugin must export to provide this capability.
  final String function;

  static final Map<String, PluginCapability> byKey = {
    for (final c in values) c.key: c,
  };

  /// The lists a UI can show as tabs, in display order.
  static const List<PluginCapability> browse = [
    catalog,
    trending,
    ongoing,
    completed,
  ];
}

class PluginManifest {
  const PluginManifest({
    required this.id,
    required this.name,
    required this.version,
    required this.apiVersion,
    required this.entry,
    this.capabilities = const {PluginCapability.catalog},
  });

  final String id;
  final String name;
  final String version;
  final int apiVersion;
  final String entry;

  /// What this plugin declares it can do. Manifests without a `capabilities`
  /// field get `{catalog}`, which is what plugins did before capabilities
  /// existed.
  final Set<PluginCapability> capabilities;

  bool supports(PluginCapability capability) =>
      capabilities.contains(capability);

  /// The list capabilities this plugin offers, in display order.
  List<PluginCapability> get browseCapabilities => [
        for (final c in PluginCapability.browse)
          if (supports(c)) c,
      ];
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

/// One page of a paginated list (`search`, `trending`, `ongoing`, `completed`).
class PluginPage<T> {
  const PluginPage({required this.items, this.hasNext = false});

  final List<T> items;
  final bool hasNext;
}

class PluginEpisode {
  const PluginEpisode({required this.id, required this.title});

  /// Passed back to the plugin's `getStreams({ id })`.
  final String id;
  final String title;
}

class ItemDetail {
  const ItemDetail({
    required this.item,
    this.genres = const [],
    this.status,
    this.episodes = const [],
  });

  /// Id, title, description and cover of the item.
  final CatalogItem item;
  final List<String> genres;
  final String? status;
  final List<PluginEpisode> episodes;
}

/// A way to watch one episode, as listed by `getStreams`.
class StreamSource {
  const StreamSource({
    required this.id,
    required this.label,
    this.url,
    this.extra,
  });

  final String id;
  final String label;

  /// Directly playable (or embeddable) URL, when the plugin already knows it.
  final String? url;

  /// Opaque JSON the plugin wants back in `resolveStream` (a token, an
  /// embed id...). Treat it as data; never interpret it in the app.
  final Object? extra;

  Map<String, Object?> toJson() => {
        'id': id,
        'label': label,
        'url': url,
        'extra': extra,
      };
}

/// A playable stream, as returned by `resolveStream`.
class ResolvedStream {
  const ResolvedStream({
    required this.url,
    this.type,
    this.headers = const {},
  });

  final String url;

  /// A hint such as `hls`, `mp4` or `dash`; null when unknown.
  final String? type;

  /// Headers the player must send (Referer, ...).
  final Map<String, String> headers;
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
