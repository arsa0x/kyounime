import 'package:dio/dio.dart';
import 'package:kyounime_scraper/models/video_download.dart';
import 'package:kyounime_scraper/models/video_source_model.dart';
import 'package:kyounime_scraper/models/video_stream_model.dart';

abstract class VideoExtractor {
  final Dio client;
  bool canHandle(VideoSourceModel videoSource);

  const VideoExtractor({required this.client});
}

abstract interface class StreamVideoExtractor implements VideoExtractor {
  Future<VideoStreamModel> extractStream(VideoSourceModel videoSource);
}

abstract interface class DownloadVideoExtractor implements VideoExtractor {
  Future<VideoDownload> extractDownload(VideoSourceModel videoSource);
}
