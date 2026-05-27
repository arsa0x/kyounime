import 'package:isar_community/isar.dart';
import 'package:kyounime/core/databases/anime_item_db.dart';

part "anime_cache_db.g.dart";

@collection
class AnimeCacheDb {
  Id id = Isar.autoIncrement;

  @Index(unique: true)
  late String key;

  late DateTime cachedAt;

  List<AnimeItemDb> items = [];
}
