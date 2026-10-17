import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import '../models/plugin_manifest.dart';

class PluginRepository {
  static const examplePluginId = 'kyounime.sample';
  Future<Directory> get pluginsDirectory async {
    final support = await getApplicationSupportDirectory();
    final directory = Directory('${support.path}${Platform.pathSeparator}plugins');
    await directory.create(recursive: true);
    return directory;
  }

  Future<Directory> _pluginDirectory(String id) async {
    if (!RegExp(r'^[a-z0-9][a-z0-9._-]{1,63}$').hasMatch(id)) {
      throw const FormatException('Invalid plugin ID.');
    }
    final root = await pluginsDirectory;
    return Directory('${root.path}${Platform.pathSeparator}$id');
  }

  Future<void> installExample() async {
    final dir = await _pluginDirectory(examplePluginId);
    await dir.create(recursive: true);
    final manifest = await rootBundle.loadString('assets/plugins/example/manifest.json');
    final script = await rootBundle.loadString('assets/plugins/example/index.js');
    await File('${dir.path}${Platform.pathSeparator}manifest.json').writeAsString(manifest, flush: true);
    await File('${dir.path}${Platform.pathSeparator}index.js').writeAsString(script, flush: true);
  }

  Future<List<PluginManifest>> discover() async {
    final root = await pluginsDirectory;
    final result = <PluginManifest>[];
    await for (final entity in root.list(followLinks: false)) {
      if (entity is! Directory) continue;
      final file = File('${entity.path}${Platform.pathSeparator}manifest.json');
      if (await FileSystemEntity.type(file.path, followLinks: false) == FileSystemEntityType.link) continue;
      if (!await file.exists()) continue;
      try {
        final value = jsonDecode(await file.readAsString());
        if (value is Map<String, dynamic>) {
          final manifest = PluginManifest.fromJson(value);
          if (entity.uri.pathSegments.where((part) => part.isNotEmpty).last == manifest.id) result.add(manifest);
        }
      } on Object {
        // Malformed plugins are isolated from healthy installed plugins.
      }
    }
    return List.unmodifiable(result);
  }

  Future<String> readManifest(String id) async {
    final dir = await _pluginDirectory(id);
    final file = File('${dir.path}${Platform.pathSeparator}manifest.json');
    if (await FileSystemEntity.type(file.path, followLinks: false) == FileSystemEntityType.link) throw const FileSystemException('Plugin manifest must not be a symbolic link.');
    if (!await file.exists()) throw const FileSystemException('Plugin manifest is missing.');
    return file.readAsString();
  }

  Future<String> readEntry(PluginManifest manifest) async {
    if (manifest.entry != 'index.js') throw const FormatException('Only index.js is supported.');
    final dir = await _pluginDirectory(manifest.id);
    final file = File('${dir.path}${Platform.pathSeparator}index.js');
    if (await FileSystemEntity.type(file.path, followLinks: false) == FileSystemEntityType.link) throw const FileSystemException('Plugin entry must not be a symbolic link.');
    if (!await file.exists()) throw const FileSystemException('Plugin entry file is missing.');
    final source = await file.readAsString();
    if (source.length > 1024 * 1024) throw const FormatException('Plugin entry file exceeds the 1 MiB limit.');
    return source;
  }
}
