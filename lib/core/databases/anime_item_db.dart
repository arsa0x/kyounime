import 'package:isar_community/isar.dart';
import 'package:kyounime_scraper/core/models/anime_source.dart';
import 'package:kyounime_scraper/core/models/anime_status.dart';
import 'package:kyounime_scraper/core/models/anime_type.dart';

part 'anime_item_db.g.dart';

@embedded
class AnimeItemDb {
  late String title;
  late String url;
  late String id;
  late String poster;
  // String? posterPath;
  late String? cover;
  // String? coverPath;

  @enumerated
  late AnimeSource source;

  String? episode;
  String? studio;
  String? score;

  @enumerated
  late AnimeStatus status;

  @enumerated
  late AnimeType animeType;

  DateTime? releaseDate;

  List<String> genre = [];
}
