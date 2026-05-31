import 'package:kyounime_scraper/core/models/anime_stream.dart';

abstract class Extractor {
  String get name;

  bool canHandle(String url);

  Future<List<AnimeStream>> extract(String url);
}
