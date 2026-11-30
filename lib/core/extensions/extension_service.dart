import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:kyounime/src/rust/api/catalog.dart' as rust_catalog;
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
      final extensionDirectory = Directory(
        '${supportDirectory.path}${Platform.pathSeparator}extensions',
      );
      await extensionDirectory.create(recursive: true);
      _extensionDirectory = extensionDirectory;

      await _guard(() => rust.initExtensions(rootDir: extensionDirectory.path));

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

    if (!RegExp(r'^[a-z0-9][a-z0-9._-]{0,63}
  Future<types.InstallResult> installExtension(List<int> package) {
    _requireInitialized();
    return _enqueueMutation(
      () => _guard(() => rust.installExtension(package: package)),
    );
  }

  Future<types.InstallResult> installExtensionFromFile(String path) {
    _requireInitialized();
    return _enqueueMutation(
      () => _guard(() => rust.installExtensionFromFile(path: path)),
    );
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
    return _enqueueMutation(
      () => _guard(() => rust.uninstallExtension(id: id)),
    );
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

  Future<types.ContentPage> fetchTrending({
    required String extensionId,
    required int page,
  }) {
    _requireInitialized();
    return _guard(
      () => rust.fetchTrending(extensionId: extensionId, page: page),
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

  /// Turns an extension's [source] into a stream the player can open.
  ///
  /// Direct streams come back unchanged; embed pages of supported providers
  /// are resolved in Rust. Does not need the extension manager, but is kept
  /// behind the same initialization check as the rest of the service.
  Future<types.ResolvedMedia> resolveMedia(types.MediaSource source) {
    _requireInitialized();
    return _guard(() => rust_media.resolveMedia(source: source));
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
).hasMatch(extensionId) ||
        !RegExp(r'^[a-z][a-z0-9_-]{0,31}
  Future<types.InstallResult> installExtension(List<int> package) {
    _requireInitialized();
    return _enqueueMutation(
      () => _guard(() => rust.installExtension(package: package)),
    );
  }

  Future<types.InstallResult> installExtensionFromFile(String path) {
    _requireInitialized();
    return _enqueueMutation(
      () => _guard(() => rust.installExtensionFromFile(path: path)),
    );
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
    return _enqueueMutation(
      () => _guard(() => rust.uninstallExtension(id: id)),
    );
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

  Future<types.ContentPage> fetchTrending({
    required String extensionId,
    required int page,
  }) {
    _requireInitialized();
    return _guard(
      () => rust.fetchTrending(extensionId: extensionId, page: page),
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

  /// Turns an extension's [source] into a stream the player can open.
  ///
  /// Direct streams come back unchanged; embed pages of supported providers
  /// are resolved in Rust. Does not need the extension manager, but is kept
  /// behind the same initialization check as the rest of the service.
  Future<types.ResolvedMedia> resolveMedia(types.MediaSource source) {
    _requireInitialized();
    return _guard(() => rust_media.resolveMedia(source: source));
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
).hasMatch(kind)) {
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
      if (await FileSystemEntity.type(
            metadataFile.path,
            followLinks: false,
          ) !=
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
          assetPath.contains(r'\\') ||
          assetPath.contains(':') ||
          assetPath.contains('\u0000')) {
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
    return _enqueueMutation(
      () => _guard(() => rust.installExtension(package: package)),
    );
  }

  Future<types.InstallResult> installExtensionFromFile(String path) {
    _requireInitialized();
    return _enqueueMutation(
      () => _guard(() => rust.installExtensionFromFile(path: path)),
    );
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
    return _enqueueMutation(
      () => _guard(() => rust.uninstallExtension(id: id)),
    );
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

  Future<types.ContentPage> fetchTrending({
    required String extensionId,
    required int page,
  }) {
    _requireInitialized();
    return _guard(
      () => rust.fetchTrending(extensionId: extensionId, page: page),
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

  /// Turns an extension's [source] into a stream the player can open.
  ///
  /// Direct streams come back unchanged; embed pages of supported providers
  /// are resolved in Rust. Does not need the extension manager, but is kept
  /// behind the same initialization check as the rest of the service.
  Future<types.ResolvedMedia> resolveMedia(types.MediaSource source) {
    _requireInitialized();
    return _guard(() => rust_media.resolveMedia(source: source));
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
