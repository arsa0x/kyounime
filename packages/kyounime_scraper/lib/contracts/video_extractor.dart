import 'package:kyounime_scraper/models/video_download.dart';
import 'package:kyounime_scraper/models/video_source_model.dart';
import 'package:kyounime_scraper/models/video_stream_model.dart';

abstract interface class VideoExtractor {
  String get id;
  int get priority => 0;
  Set<String> get domains;
  bool get handlesAllHosts => false;
  bool canHandle(VideoSourceModel ref);
}

abstract interface class StreamVideoExtractor implements VideoExtractor {
  Future<VideoStreamModel> extractStream(VideoSourceModel reference);
}

abstract interface class DownloadVideoExtractor implements VideoExtractor {
  Future<VideoDownload> extractDownload(VideoSourceModel reference);
}
