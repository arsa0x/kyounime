import 'dart:io';
import "package:path/path.dart" as path;
import 'package:path_provider/path_provider.dart';

class AppDirectory {
  static const appName = "kyounime";

  static late Directory root;
  static late Directory downloads;
  static late Directory cache;
  static late Directory database;

  static Future<void> init() async {
    final dir = await getApplicationDocumentsDirectory();
    root = Directory(path.join(dir.path, appName));
    downloads = Directory(path.join(root.path, "downloads"));
    cache = Directory(path.join(root.path, ".cache"));
    database = Directory(path.join(root.path, ".db"));

    await _createAll();
  }

  static Future<void> _createAll() async {
    final dirs = [root, downloads, cache, database];
    for (final dir in dirs) {
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
    }
  }
}
