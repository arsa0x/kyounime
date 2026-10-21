import 'dart:io';

import 'package:path/path.dart' as p;

import 'models.dart';
import 'plugin_archive.dart';
import 'plugin_validator.dart';

typedef PluginRootProvider = Future<Directory> Function();
typedef AssetTextLoader = Future<String> Function(String assetPath);

/// Filesystem access and discovery. Installed plugins live in
/// `<plugin root>/<plugin id>/{manifest.json,<entry>}`.
///
/// In the app the root is `getApplicationSupportDirectory()/plugins` (private
/// to the app, no storage permission needed). Tests inject a temp directory.
class PluginRepository {
  PluginRepository({
    required this.rootProvider,
    required this.assetLoader,
    this.validator = const PluginValidator(),
  });

  final PluginRootProvider rootProvider;
  final AssetTextLoader assetLoader;
  final PluginValidator validator;

  static const int maxEntryBytes = 1024 * 1024;
  static const String manifestFileName = 'manifest.json';

  Future<Directory> _root() async {
    final dir = await rootProvider();
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return dir;
  }

  /// Copies a bundled example plugin (a Flutter asset folder containing
  /// manifest.json and its entry file) into the installed plugin directory.
  /// Validates before writing; replaces any previous install of the same id.
  Future<PluginManifest> installFromAssets(String assetDir) async {
    final String manifestText;
    try {
      manifestText = await assetLoader('$assetDir/$manifestFileName');
    } catch (e) {
      throw PluginException(
        PluginErrorCode.assetMissing,
        'Bundled manifest not found at $assetDir/$manifestFileName.',
      );
    }
    final manifest = validator.parseManifest(manifestText);

    final String source;
    try {
      source = await assetLoader('$assetDir/${manifest.entry}');
    } catch (e) {
      throw PluginException(
        PluginErrorCode.assetMissing,
        'Bundled entry file ${manifest.entry} not found.',
      );
    }

    await _commit(manifest, manifestText, source, overwrite: true);
    return manifest;
  }

  Future<bool> isInstalled(String pluginId) async {
    validator.checkPluginId(pluginId);
    final root = await _root();
    return Directory(p.join(root.path, pluginId)).existsSync();
  }

  /// Installs an already validated package (for example from a zip). Without
  /// [overwrite], an existing plugin with the same id is left untouched and
  /// `alreadyInstalled` is thrown.
  Future<PluginManifest> installPackage(
    PluginPackage package, {
    required bool overwrite,
  }) async {
    // Re-validate: never trust that the caller did.
    final manifest = validator.parseManifest(package.manifestText);
    if (manifest.id != package.manifest.id ||
        manifest.entry != package.manifest.entry) {
      throw const PluginException(
        PluginErrorCode.invalidManifest,
        'Package manifest is inconsistent.',
      );
    }
    if (!overwrite && await isInstalled(manifest.id)) {
      throw PluginException(
        PluginErrorCode.alreadyInstalled,
        'Plugin "${manifest.id}" is already installed.',
      );
    }
    await _commit(
      manifest,
      package.manifestText,
      package.entrySource,
      overwrite: overwrite,
    );
    return manifest;
  }

  /// Writes to a staging folder, then swaps it in. On any failure the staging
  /// folder is removed and a previous install is kept unless the swap itself
  /// had already started.
  Future<void> _commit(
    PluginManifest manifest,
    String manifestText,
    String source, {
    required bool overwrite,
  }) async {
    final root = await _root();
    final target = Directory(p.join(root.path, manifest.id));
    final staging = Directory(p.join(root.path, '.staging-${manifest.id}'));
    try {
      if (staging.existsSync()) staging.deleteSync(recursive: true);
      staging.createSync(recursive: true);
      File(p.join(staging.path, manifestFileName)).writeAsStringSync(manifestText);
      File(p.join(staging.path, manifest.entry)).writeAsStringSync(source);
      if (target.existsSync()) {
        if (!overwrite) {
          throw PluginException(
            PluginErrorCode.alreadyInstalled,
            'Plugin "${manifest.id}" is already installed.',
          );
        }
        target.deleteSync(recursive: true);
      }
      staging.renameSync(target.path);
    } on FileSystemException catch (e) {
      if (staging.existsSync()) staging.deleteSync(recursive: true);
      throw PluginException(
        PluginErrorCode.readFailed,
        'Could not install plugin: ${e.message}',
      );
    } on PluginException {
      if (staging.existsSync()) staging.deleteSync(recursive: true);
      rethrow;
    }
  }

  /// Lists every plugin directory. Broken plugins are returned with an error
  /// instead of being skipped, so the UI can surface them.
  Future<List<InstalledPlugin>> discover() async {
    final root = await _root();
    final result = <InstalledPlugin>[];
    final dirs = root
        .listSync(followLinks: false)
        .whereType<Directory>()
        .where((d) => !p.basename(d.path).startsWith('.'))
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));
    for (final dir in dirs) {
      final name = p.basename(dir.path);
      try {
        final manifest = _loadManifest(dir);
        result.add(InstalledPlugin(directoryName: name, manifest: manifest));
      } on PluginException catch (e) {
        result.add(InstalledPlugin(directoryName: name, error: e));
      }
    }
    return result;
  }

  PluginManifest _loadManifest(Directory dir) {
    final file = File(p.join(dir.path, manifestFileName));
    if (FileSystemEntity.typeSync(file.path, followLinks: false) !=
        FileSystemEntityType.file) {
      throw const PluginException(
        PluginErrorCode.manifestMissing,
        'manifest.json is missing.',
      );
    }
    final String text;
    try {
      text = file.readAsStringSync();
    } on FileSystemException catch (e) {
      throw PluginException(
        PluginErrorCode.readFailed,
        'Could not read manifest.json: ${e.message}',
      );
    }
    final manifest = validator.parseManifest(text);
    if (manifest.id != p.basename(dir.path)) {
      throw PluginException(
        PluginErrorCode.invalidManifest,
        'Manifest id "${manifest.id}" does not match its folder '
        '"${p.basename(dir.path)}".',
      );
    }
    return manifest;
  }

  /// Reads the plugin's entry script. Only a plain, non-symlink file directly
  /// inside the plugin directory is accepted.
  Future<String> readEntrySource(PluginManifest manifest) async {
    validator.checkPluginId(manifest.id);
    validator.checkEntryPath(manifest.entry);
    final root = await _root();
    final path = p.join(root.path, manifest.id, manifest.entry);
    if (!p.isWithin(root.path, path)) {
      throw const PluginException(
        PluginErrorCode.invalidEntryPath,
        'Entry path escapes the plugin directory.',
      );
    }
    if (FileSystemEntity.typeSync(path, followLinks: false) !=
        FileSystemEntityType.file) {
      throw PluginException(
        PluginErrorCode.entryMissing,
        'Entry file "${manifest.entry}" is missing.',
      );
    }
    final file = File(path);
    try {
      if (file.lengthSync() > maxEntryBytes) {
        throw const PluginException(
          PluginErrorCode.readFailed,
          'Entry file is larger than 1 MiB.',
        );
      }
      return file.readAsStringSync();
    } on FileSystemException catch (e) {
      throw PluginException(
        PluginErrorCode.readFailed,
        'Could not read entry file: ${e.message}',
      );
    } on FormatException {
      throw const PluginException(
        PluginErrorCode.readFailed,
        'Entry file is not valid UTF-8.',
      );
    }
  }

  Future<void> uninstall(String pluginId) async {
    validator.checkPluginId(pluginId);
    final root = await _root();
    final dir = Directory(p.join(root.path, pluginId));
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  }
}
