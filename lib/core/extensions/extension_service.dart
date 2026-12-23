import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:kyounime/src/rust/api/catalog.dart' as rust_catalog;
import 'package:kyounime/src/rust/api/persistence.dart' as rust_persistence;
import 'package:kyounime/src/rust/persistence/bookmarks.dart' as rust_bookmark;
import 'package:kyounime/src/rust/persistence/progress.dart' as rust_progress;
import 'package:kyounime/src/rust/api/extensions.dart' as rust;
import 'package:kyounime/src/rust/api/media.dart' as rust_media;
import 'package:kyounime/src/rust/api/types.dart' as types;
import 'package:kyounime/src/rust/frb_generated.dart';
import 'package:path_provider/path_provider.dart';

import 'extension_failure.dart';
import 'serial_task_queue.dart';

/// Lifecycle state of the application-wide extension service.
enum ExtensionServiceStatus { uninitialized, initializing, initialized, failed }

/// Application boundary for the Rust-backed extension system.
///
/// Widgets and feature-level state objects should depend on this service,
/// rather than importing generated FRB bindings directly.
class ExtensionService {
  ExtensionService._();

  static final ExtensionService instance = ExtensionService._();

  Future<void>? _initialization;
  final _mutationQueue = SerialTaskQueue();
  ExtensionServiceStatus _status = ExtensionServiceStatus.uninitialized;
  Object? _initializationError;
  Directory? _extensionDirectory;
  static const _disabledExtensionsKey = 'extensions.disabled_ids';
  static const _catalogOriginsKey = 'extensions.catalog_origins';
  final Set<String> _disabledExtensionIds = <String>{};

  ExtensionServiceStatus get status => _status;

  bool get isInitialized => _status == ExtensionServiceStatus.initialized;

  bool get isInitializing => _status == ExtensionServiceStatus.initializing;

  Object? get initializationError => _initializationError;

  /// Initializes FRB and opens the extension manager in app-private storage.
  ///
  /// Concurrent callers share the same initialization future. A failed
  /// initialization can be retried by calling this method again.
  Future<void> initialize() {
    if (isInitialized) return Future<void>.value();

    final pending = _initialization;
    if (pending != null) return pending;

    _status = ExtensionServiceStatus.initializing;
    _initializationError = null;

    final future = _initialize();
    _initialization = future;
    return future;
  }

  Future<void> _initialize() async {
    try {
      await RustLib.init();

      final supportDirectory = await getApplicationSupportDirectory();

      // database
      final databasePath =
          '${supportDirectory.path}${Platform.pathSeparator}kyounime.db';
      await rust_persistence.initPersistence(databasePath: databasePath);

      // extension
      final extensionDirectory = Directory(
        '${supportDirectory.path}${Platform.pathSeparator}extensions',
      );
      await extensionDirectory.create(recursive: true);
      _extensionDirectory = extensionDirectory;

      await _guard(() => rust.initExtensions(rootDir: extensionDirectory.path));
      await _restoreExtensionStates();

      _status = ExtensionServiceStatus.initialized;
    } catch (error) {
      _initializationError = error;
      _status = ExtensionServiceStatus.failed;
      rethrow;
    } finally {
      _initialization = null;
    }
  }

  void _requireInitialized() {
    if (!isInitialized) {
      throw ExtensionFailure(
        kind: types.ErrorKind.notInitialized,
        message: switch (_status) {
          ExtensionServiceStatus.initializing =>
            'The extension service is still initializing.',
          ExtensionServiceStatus.failed => 'The extension service failed to initialize. Call initialize() to retry.',
          _ => 'ExtensionService.initialize() must be called first.',
        },
      );
    }
  }

  /// Runs manager mutations sequentially.
  ///
  /// Install, uninstall, and rescan all modify the same extension registry.
  /// Serializing them avoids overlapping filesystem and registry operations.
  Future<T> _enqueueMutation<T>(Future<T> Function() operation) {
    return _mutationQueue.run(operation);
  }

  T _guardSync<T>(T Function() action) {
    try {
      return action();
    } on types.ExtensionError catch (error) {
      throw ExtensionFailure.fromRust(error);
    }
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on types.ExtensionError catch (error) {
      throw ExtensionFailure.fromRust(error);
    }
  }

  Future<void> _restoreExtensionStates() async {
    final stored = await rust_persistence.getPreference(
      key: _disabledExtensionsKey,
    );
    if (stored == null || stored.isEmpty) return;

    try {
      final decoded = jsonDecode(stored);
      if (decoded is! List) throw const FormatException('Expected a list.');
      final requested = decoded.whereType<String>().toSet();
      final installed = rust.listExtensions().map((extension) => extension.id).toSet();
      _disabledExtensionIds
        ..clear()
        ..addAll(requested.intersection(installed));

      for (final id in _disabledExtensionIds) {
        rust.setExtensionEnabled(id: id, enabled: false);
      }

      if (_disabledExtensionIds.length != requested.length) {
        await rust_persistence.setPreference(
          key: _disabledExtensionsKey,
          value: jsonEncode(_disabledExtensionIds.toList()..sort()),
        );
      }
    } on FormatException {
      _disabledExtensionIds.clear();
      await rust_persistence.setPreference(
        key: _disabledExtensionsKey,
        value: '[]',
      );
    }
  }

  Future<void> _removeCatalogOrigin(String id) async {
    try {
      final stored = await rust_persistence.getPreference(key: _catalogOriginsKey);
      if (stored == null || stored.isEmpty) return;
      final decoded = jsonDecode(stored);
      if (decoded is! Map || !decoded.containsKey(id)) return;
      final origins = <String, String>{
        for (final entry in decoded.entries)
          if (entry.key is String && entry.value is String)
            entry.key as String: entry.value as String,
      };
      origins.remove(id);
      await rust_persistence.setPreference(
        key: _catalogOriginsKey,
        value: jsonEncode(origins),
      );
    } catch (_) {
      // Origin metadata is advisory; it must never invalidate a successful
      // local install or uninstall.
    }
  }

  bool isExtensionEnabled(String id) {
    _requireInitialized();
    return _guardSync(() => rust.isExtensionEnabled(id: id));
  }

  Future<void> setExtensionEnabled({
    required String id,
    required bool enabled,
  }) {
    _requireInitialized();
    return _enqueueMutation(() async {
      final previous = Set<String>.of(_disabledExtensionIds);
      if (enabled) {
        _disabledExtensionIds.remove(id);
      } else {
        _disabledExtensionIds.add(id);
      }

      final serialized = jsonEncode(_disabledExtensionIds.toList()..sort());
      await rust_persistence.setPreference(
        key: _disabledExtensionsKey,
        value: serialized,
      );

      try {
        _guardSync(() => rust.setExtensionEnabled(id: id, enabled: enabled));
      } catch (_) {
        _disabledExtensionIds
          ..clear()
          ..addAll(previous);
        await rust_persistence.setPreference(
          key: _disabledExtensionsKey,
          value: jsonEncode(previous.toList()..sort()),
        );
        rethrow;
      }
    });
  }

  /// Saves a title to the local library.
  Future<void> addBookmark({
    required types.ContentKind contentKind,
    required String extensionId,
    required String contentId,
    required String title,
    String? poster,
    String? url,
  }) {
    _requireInitialized();
    return rust_persistence.addBookmark(
      contentKind: contentKind,
      extensionId: extensionId,
      contentId: contentId,
      title: title,
      poster: poster,
      url: url,
    );
  }

  /// Returns saved titles, newest first.
  Future<List<rust_bookmark.Bookmark>> listBookmarks() {
    _requireInitialized();
    return rust_persistence.listBookmarks();
  }

  /// Checks whether a title is already saved.
  Future<bool> isBookmarked({
    required types.ContentKind contentKind,
    required String extensionId,
    required String contentId,
  }) {
    _requireInitialized();
    return rust_persistence.isBookmarked(
      contentKind: contentKind,
      extensionId: extensionId,
      contentId: contentId,
    );
  }

  /// Removes a title from the local library.
  Future<void> removeBookmark({
    required types.ContentKind contentKind,
    required String extensionId,
    required String contentId,
  }) {
    _requireInitialized();
    return rust_persistence.removeBookmark(
      contentKind: contentKind,
      extensionId: extensionId,
      contentId: contentId,
    );
  }

  /// Saves or updates an episode/chapter progress record in the Rust database.
  Future<void> saveProgress(rust_progress.ContentProgress progress) {
    _requireInitialized();
    return rust_persistence.saveProgress(progress: progress);
  }

  /// Reads progress for one episode or chapter.
  Future<rust_progress.ContentProgress?> getProgress({
    required types.ProgressKind kind,
    required String extensionId,
    required String contentId,
    required String entryId,
  }) {
    _requireInitialized();
    return rust_persistence.getProgress(
      kind: kind,
      extensionId: extensionId,
      contentId: contentId,
      entryId: entryId,
    );
  }

  /// Reads the latest progress for a title.
  Future<rust_progress.ContentProgress?> getLatestProgress({
    required types.ProgressKind kind,
    required String extensionId,
    required String contentId,
  }) {
    _requireInitialized();
    return rust_persistence.getLatestProgress(
      kind: kind,
      extensionId: extensionId,
      contentId: contentId,
    );
  }

  /// Deletes progress for one episode or chapter.
  Future<void> deleteProgress({
    required types.ProgressKind kind,
    required String extensionId,
    required String contentId,
    required String entryId,
  }) {
    _requireInitialized();
    return rust_persistence.deleteProgress(
      kind: kind,
      extensionId: extensionId,
      contentId: contentId,
      entryId: entryId,
    );
  }

  /// Reads a persisted application preference.
  Future<String?> getPreference(String key) {
    _requireInitialized();
    return rust_persistence.getPreference(key: key);
  }

  /// Inserts or updates a persisted application preference.
  Future<void> setPreference(String key, String value) {
    _requireInitialized();
    return rust_persistence.setPreference(key: key, value: value);
  }

  List<types.ExtensionInfo> listExtensions() {
    _requireInitialized();
    return _guardSync(rust.listExtensions);
  }

  List<types.ExtensionInfo> listExtensionsSupporting({
    required types.CapabilityKind capability,
    List<types.ContentKind> contentKinds = const [],
  }) {
    _requireInitialized();
    return _guardSync(
      () => rust.listExtensionsSupporting(
        capability: capability,
        contentKinds: contentKinds,
      ),
    );
  }

  types.ExtensionInfo? getExtension(String id) {
    _requireInitialized();
    return _guardSync(() => rust.getExtension(id: id));
  }

  /// Resolves manifest-declared headers for a specific image URL.
  ///
  /// The image request itself stays in Flutter so Image.network and Flutter's
  /// image cache continue to work normally.
  Map<String, String> resolveImageHeaders({
    required String extensionId,
    required String imageUrl,
  }) {
    _requireInitialized();
    return _guardSync(
      () => rust.resolveImageHeaders(
        extensionId: extensionId,
        imageUrl: imageUrl,
      ),
    );
  }

  List<types.BrokenExtensionInfo> brokenExtensions() {
    _requireInitialized();
    return _guardSync(rust.brokenExtensions);
  }

  /// Resolves a packaged presentation asset for an installed extension.
  ///
  /// Asset paths come from metadata.json and are treated as untrusted. The
  /// resolver rejects traversal, absolute paths, symlinks, and oversized files.
  Future<File?> extensionAssetFile({
    required String extensionId,
    String kind = 'icon',
  }) async {
    _requireInitialized();

    if (!RegExp(r'^[a-z0-9][a-z0-9._-]{0,63}$').hasMatch(extensionId) ||
        !RegExp(r'^[a-z][a-z0-9_-]{0,31}$').hasMatch(kind)) {
      return null;
    }

    final root = _extensionDirectory;
    if (root == null) return null;

    try {
      final extensionDirectory = Directory(
        '${root.path}${Platform.pathSeparator}$extensionId',
      );
      if (await FileSystemEntity.type(
            extensionDirectory.path,
            followLinks: false,
          ) !=
          FileSystemEntityType.directory) {
        return null;
      }

      final metadataFile = File(
        '${extensionDirectory.path}${Platform.pathSeparator}metadata.json',
      );
      if (await FileSystemEntity.type(metadataFile.path, followLinks: false) !=
          FileSystemEntityType.file) {
        return null;
      }

      final decoded = jsonDecode(await metadataFile.readAsString());
      if (decoded is! Map) return null;
      final assets = decoded['assets'];
      if (assets is! Map) return null;
      final assetPath = assets[kind];
      if (assetPath is! String ||
          assetPath.isEmpty ||
          assetPath.startsWith('/') ||
          assetPath.codeUnits.contains(92) ||
          assetPath.contains(':') ||
          assetPath.contains(String.fromCharCode(0))) {
        return null;
      }

      final parts = assetPath.split('/');
      if (parts.any((part) => part.isEmpty || part == '.' || part == '..')) {
        return null;
      }
      final extension = parts.last.toLowerCase();
      if (!extension.endsWith('.png') && !extension.endsWith('.webp')) {
        return null;
      }

      var current = extensionDirectory.path;
      for (var index = 0; index < parts.length; index++) {
        current = '$current${Platform.pathSeparator}${parts[index]}';
        final type = await FileSystemEntity.type(current, followLinks: false);
        if (type == FileSystemEntityType.link) return null;
        if (index == parts.length - 1) {
          if (type != FileSystemEntityType.file) return null;
        } else if (type != FileSystemEntityType.directory) {
          return null;
        }
      }

      final file = File(current);
      if (await file.length() > 512 * 1024) return null;
      return file;
    } on FileSystemException {
      return null;
    } on FormatException {
      return null;
    }
  }

  Future<types.InstallResult> installExtension(List<int> package) {
    _requireInitialized();
    return _enqueueMutation(() async {
      final result = await _guard(() => rust.installExtension(package: package));
      await _removeCatalogOrigin(result.extension_.id);
      return result;
    });
  }

  Future<types.InstallResult> installExtensionFromFile(String path) {
    _requireInitialized();
    return _enqueueMutation(() async {
      final result = await _guard(() => rust.installExtensionFromFile(path: path));
      await _removeCatalogOrigin(result.extension_.id);
      return result;
    });
  }

  /// The catalog URL the core uses when none is given.
  String defaultCatalogUrl() => rust_catalog.defaultCatalogUrl();

  /// Downloads and lists the online catalog. Passing null uses the default.
  Future<types.CatalogListing> fetchCatalog({String? catalogUrl}) {
    _requireInitialized();
    return _guard(() => rust_catalog.fetchCatalog(catalogUrl: catalogUrl));
  }

  /// Installs [id] from the catalog. The core downloads, verifies and installs
  /// it; the caller never supplies a URL or checksum.
  Future<types.InstallResult> installCatalogExtension({
    required String id,
    String? catalogUrl,
  }) {
    _requireInitialized();
    return _enqueueMutation(
      () => _guard(
        () => rust_catalog.installCatalogExtension(
          catalogUrl: catalogUrl,
          id: id,
        ),
      ),
    );
  }

  Future<void> uninstallExtension(String id) {
    _requireInitialized();
    return _enqueueMutation(() async {
      await _guard(() => rust.uninstallExtension(id: id));
      if (_disabledExtensionIds.remove(id)) {
        await rust_persistence.setPreference(
          key: _disabledExtensionsKey,
          value: jsonEncode(_disabledExtensionIds.toList()..sort()),
        );
      }
      await _removeCatalogOrigin(id);
    });
  }

  Future<void> rescanExtensions() {
    _requireInitialized();
    return _enqueueMutation(() => _guard(rust.rescanExtensions));
  }

  int evictIdleExtensions() {
    _requireInitialized();
    return _guardSync(rust.evictIdleExtensions);
  }

  void unloadAllExtensions() {
    _requireInitialized();
    _guardSync(rust.unloadAllExtensions);
  }

  int runningExtensionCount() {
    _requireInitialized();
    return _guardSync(rust.runningExtensionCount);
  }

  Future<types.ContentPage> fetchOngoing({
    required String extensionId,
    required int page,
  }) {
    _requireInitialized();
    return _guard(
      () => rust.fetchOngoing(extensionId: extensionId, page: page),
    );
  }

  Future<types.ContentPage> fetchComplete({
    required String extensionId,
    required int page,
  }) {
    _requireInitialized();
    return _guard(
      () => rust.fetchComplete(extensionId: extensionId, page: page),
    );
  }

  Future<types.ContentPage> fetchTrending({
    required String extensionId,
    required int page,
  }) {
    _requireInitialized();
    return _guard(
      () => rust.fetchTrending(extensionId: extensionId, page: page),
    );
  }

  Future<types.ContentPage> fetchUpcoming({
    required String extensionId,
    required int page,
  }) {
    _requireInitialized();
    return _guard(
      () => rust.fetchUpcoming(extensionId: extensionId, page: page),
    );
  }

  Future<types.ContentPage> searchExtension({
    required String extensionId,
    required String query,
    required int page,
  }) {
    _requireInitialized();
    return _guard(
      () => rust.searchExtension(
        extensionId: extensionId,
        query: query,
        page: page,
      ),
    );
  }

  Future<List<types.Genre>> fetchGenres({
    required String extensionId,
    required types.ContentKind contentKind,
  }) {
    _requireInitialized();
    return _guard(
      () => rust.fetchGenres(
        extensionId: extensionId,
        contentKind: contentKind,
      ),
    );
  }

  Future<types.ContentPage> searchByGenre({
    required String extensionId,
    required String genreId,
    required types.ContentKind contentKind,
    required int page,
  }) {
    _requireInitialized();
    return _guard(
      () => rust.searchByGenre(
        extensionId: extensionId,
        genreId: genreId,
        contentKind: contentKind,
        page: page,
      ),
    );
  }

  Future<types.ContentDetails> fetchDetails({
    required String extensionId,
    required String contentId,
  }) {
    _requireInitialized();
    return _guard(
      () => rust.fetchDetails(extensionId: extensionId, contentId: contentId),
    );
  }

  Future<List<types.MediaSource>> fetchSources({
    required String extensionId,
    required String contentId,
    required String episodeId,
  }) {
    _requireInitialized();
    return _guard(
      () => rust.fetchSources(
        extensionId: extensionId,
        contentId: contentId,
        episodeId: episodeId,
      ),
    );
  }

  /// Turns a [source] from extension [extensionId] into a stream the player
  /// can open.
  ///
  /// Direct streams come back unchanged; embed pages are resolved by that
  /// extension, with the built-in Rust resolvers as a fallback.
  Future<types.ResolvedMedia> resolveMedia({
    required String extensionId,
    required types.MediaSource source,
  }) {
    _requireInitialized();
    return _guard(
      () => rust_media.resolveMedia(extensionId: extensionId, source: source),
    );
  }

  Stream<types.SourceSearchResult> searchAllExtensions({
    required String query,
    required int page,
    List<types.ContentKind> contentKinds = const [],
    int? concurrency,
    int? timeoutSecs,
  }) async* {
    _requireInitialized();
    try {
      yield* rust.searchAllExtensions(
        query: query,
        page: page,
        contentKinds: contentKinds,
        concurrency: concurrency,
        timeoutSecs: timeoutSecs,
      );
    } on types.ExtensionError catch (error) {
      throw ExtensionFailure.fromRust(error);
    }
  }
}
