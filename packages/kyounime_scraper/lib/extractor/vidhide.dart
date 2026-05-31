import 'package:kyounime_scraper/core/interfaces/extractor.dart';
import 'package:kyounime_scraper/core/models/anime_stream.dart';

class Vidhide extends Extractor {
  @override
  String get name => "vidhide";

  @override
  bool canHandle(String url) {
    return true;
  }

  @override
  Future<List<AnimeStream>> extract(String url) async {
    return [];
  }
}
