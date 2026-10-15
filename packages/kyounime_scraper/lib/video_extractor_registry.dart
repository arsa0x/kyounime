import 'package:dio/dio.dart';
import 'package:kyounime_scraper/extractors/vidhide_extractor.dart';
import 'package:kyounime_scraper/kyounime_anime.dart';

class VideoExtractorRegistry {
  final Dio client;
  final List<VideoExtractor> extractors;

  VideoExtractorRegistry({required this.client})
    : extractors = [VidhideExtractor(client: client)];

  VideoExtractor? findExtractor(VideoSourceModel source) {
    for (final extractor in extractors) {
      if (extractor.canHandle(source)) {
        return extractor;
      }
    }

    return null;
  }

  Future<VideoStreamModel> extractStream(VideoSourceModel source) async {
    final extractor = findExtractor(source);

    if (extractor is! StreamVideoExtractor) {
      throw UnsupportedError('No stream extractor available for ${source.url}');
    }

    return extractor.extractStream(source);
  }

  Future<VideoDownload> extractDownload(VideoSourceModel source) async {
    final extractor = findExtractor(source);

    if (extractor is! DownloadVideoExtractor) {
      throw UnsupportedError(
        'No download extractor available for ${source.url}',
      );
    }

    return extractor.extractDownload(source);
  }
}
