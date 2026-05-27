import 'package:isar_community/isar.dart';
import 'package:kyounime/core/databases/anime_cache_db.dart';
import 'package:kyounime/core/databases/app_settings_db.dart';
import 'package:kyounime/core/services/app_directory.dart';

class IsarRepository {
  static late Isar isar;

  static Future<void> init() async {
    if (Isar.instanceNames.isEmpty) {
      isar = await Isar.open([
        AppSettingsDbSchema,
        AnimeCacheDbSchema,
      ], directory: AppDirectory.database.path);
    } else {
      isar = Isar.getInstance()!;
    }
  }
}
