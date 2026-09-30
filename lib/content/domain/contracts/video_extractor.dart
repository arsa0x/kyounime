import 'package:kyounime/content/domain/models/video_download.dart';
import 'package:kyounime/content/domain/models/video_reference.dart';
import 'package:kyounime/content/domain/models/video_stream.dart';

abstract interface class VideoExtractor {
  String get id;
  int get priority => 0;
  Set<String> get domains;
  bool get handlesAllHosts => false;
  bool canHandle(VideoReference ref);
}

abstract interface class StreamVideoExtractor implements VideoExtractor {
  Future<VideoStream> extractStream(VideoReference reference);
}

abstract interface class DownloadVideoExtractor implements VideoExtractor {
  Future<VideoDownload> extractDownload(VideoReference reference);
}
