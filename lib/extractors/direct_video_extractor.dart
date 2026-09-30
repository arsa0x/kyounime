import 'package:kyounime/content/domain/contracts/video_extractor.dart';
import 'package:kyounime/content/domain/models/video_download.dart';
import 'package:kyounime/content/domain/models/video_reference.dart';
import 'package:kyounime/content/domain/models/video_stream.dart';
import 'package:kyounime/core/exception.dart';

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
  bool canHandle(VideoReference reference) {
    if (reference.kind == VideoReferenceKind.direct) {
      return true;
    }

    final path = reference.url.path.toLowerCase();

    return path.endsWith('.mp4') ||
        path.endsWith('.m4v') ||
        path.endsWith('.webm') ||
        path.endsWith('.m3u8') ||
        path.endsWith('.mpd');
  }

  @override
  Future<VideoStream> extractStream(VideoReference reference) async {
    final format = _detectFormat(reference.url);

    return VideoStream(
      url: reference.url,
      format: format,
      headers: reference.headers,
    );
  }

  @override
  Future<VideoDownload> extractDownload(VideoReference reference) async {
    final format = _detectFormat(reference.url);

    if (format == VideoStreamFormat.hls || format == VideoStreamFormat.dash) {
      throw VideoExtractionException(
        extractorId: id,
        code: VideoExtractionErrorCode.unsupported,
        message: 'Manifest stream cannot be treated as direct download.',
      );
    }

    return VideoDownload(
      url: reference.url,
      fileName: _fileName(reference.url),
      headers: reference.headers,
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
