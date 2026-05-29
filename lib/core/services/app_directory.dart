import 'dart:io';
import "package:path/path.dart" as path;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

class AppDirectory {
  static const appName = "kyounime";

  static late Directory root;
  static late Directory downloads;
  static late Directory cache;
  static late Directory database;

  static Future<void> init() async {
    String dir;

    if (Platform.isAndroid) {
      var status = await Permission.manageExternalStorage.request();
      if (status.isGranted) {
        dir = "/storage/emulated/0/";
      } else {
        throw Exception("Izin penyimpanan eksternal ditolak!");
      }
    } else {
      final docsDir = await getApplicationDocumentsDirectory();
      dir = docsDir.path;
    }

    root = Directory(path.join(dir, appName));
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
