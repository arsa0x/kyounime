import 'package:kyounime_scraper/contracts/video_extractor.dart';
import 'package:kyounime_scraper/exceptions.dart';
import 'package:kyounime_scraper/models/video_download.dart';
import 'package:kyounime_scraper/models/video_source_model.dart';
import 'package:kyounime_scraper/models/video_stream_model.dart';

class DirectVideoExtractor
    implements StreamVideoExtractor, DownloadVideoExtractor {
  @override
  String get id => 'direct';

  @override
  Set<String> get domains => const {};

  @override
  int get priority => 100;

  @override
  bool get handlesAllHosts => true;

  @override
  bool canHandle(VideoSourceModel reference) {
    if (reference.kind == VideoReferenceKind.direct) {
      return true;
    }

    final path = Uri.parse(reference.url).path.toLowerCase();

    return path.endsWith('.mp4') ||
        path.endsWith('.m4v') ||
        path.endsWith('.webm') ||
        path.endsWith('.m3u8') ||
        path.endsWith('.mpd');
  }

  @override
  Future<VideoStreamModel> extractStream(VideoSourceModel reference) async {
    return VideoStreamModel(url: reference.url, headers: reference.extra);
  }

  @override
  Future<VideoDownload> extractDownload(VideoSourceModel reference) async {
    final format = _detectFormat(Uri.parse(reference.url));

    if (format == VideoStreamFormat.hls || format == VideoStreamFormat.dash) {
      throw VideoExtractionException(
        extractorId: id,
        code: VideoExtractionErrorCode.unsupported,
        message: 'Manifest stream cannot be treated as direct download.',
      );
    }

    return VideoDownload(
      url: Uri.parse(reference.url),
      fileName: _fileName(Uri.parse(reference.url)),
      headers: reference.extra,
    );
  }

  VideoStreamFormat _detectFormat(Uri uri) {
    final path = uri.path.toLowerCase();

    if (path.endsWith('.m3u8')) {
      return VideoStreamFormat.hls;
    }

    if (path.endsWith('.mpd')) {
      return VideoStreamFormat.dash;
    }

    if (path.endsWith('.mp4') ||
        path.endsWith('.m4v') ||
        path.endsWith('.webm')) {
      return VideoStreamFormat.progressive;
    }

    return VideoStreamFormat.unknown;
  }

  String? _fileName(Uri uri) {
    if (uri.pathSegments.isEmpty) {
      return null;
    }

    return Uri.decodeComponent(uri.pathSegments.last);
  }
}
