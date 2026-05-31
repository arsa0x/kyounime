import 'package:kyounime_scraper/core/interfaces/extractor.dart';

class ExtractorRegistry {
  final List<Extractor> _extractors;

  ExtractorRegistry(this._extractors);

  Extractor? find(String url) {
    for (final extractor in _extractors) {
      if (extractor.canHandle(url)) {
        return extractor;
      }
    }

    return null;
  }
}
