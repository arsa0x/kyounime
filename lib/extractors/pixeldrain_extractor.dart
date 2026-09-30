import 'package:dio/dio.dart';
import 'package:kyounime/content/domain/contracts/video_extractor.dart';
import 'package:kyounime/content/domain/models/video_download.dart';
import 'package:kyounime/content/domain/models/video_reference.dart';
import 'package:kyounime/content/domain/models/video_stream.dart';
import 'package:kyounime/core/exception.dart';

class PixeldrainExtractor
    implements StreamVideoExtractor, DownloadVideoExtractor {
  final Dio dio;

  PixeldrainExtractor(this.dio);

  static const _domain = 'pixeldrain.com';

  @override
  String get id => 'pixeldrain';

  @override
  Set<String> get domains => const {_domain};

  @override
  int get priority => 100;

  @override
  bool get handlesAllHosts => false;

  @override
  bool canHandle(VideoReference reference) {
    final host = _normalizeHost(reference.url.host);

    if (host != _domain) {
      return false;
    }

    final segments = reference.url.pathSegments;

    if (segments.length >= 2 && segments.first == 'u') {
      return true;
    }

    if (segments.length >= 3 &&
        segments.first == 'api' &&
        segments[1] == 'file') {
      return true;
    }

    return false;
  }

  @override
  Future<VideoStream> extractStream(VideoReference reference) async {
    final id = _extractFileId(reference.url);

    await _validateFile(id);

    final url = Uri.parse('https://pixeldrain.com/api/file/$id');

    return VideoStream(
      url: url,
      format: VideoStreamFormat.progressive,
      headers: reference.headers,
    );
  }

  @override
  Future<VideoDownload> extractDownload(VideoReference reference) async {
    final id = _extractFileId(reference.url);

    final info = await _getFileInfo(id);

    final availability = info['availability'] as String? ?? '';

    if (availability.isNotEmpty) {
      throw VideoExtractionException(
        extractorId: id,
        code: VideoExtractionErrorCode.forbidden,
        message:
            info['availability_message'] as String? ??
            'Pixeldrain file is unavailable.',
      );
    }

    final fileName = info['name'] as String?;

    final url = Uri.parse('https://pixeldrain.com/api/file/$id?download');

    return VideoDownload(
      url: url,
      fileName: fileName,
      size: (info['size'] as num?)?.toInt(),
      headers: reference.headers,
    );
  }

  Future<void> _validateFile(String fileId) async {
    final info = await _getFileInfo(fileId);

    final mimeType = info['mime_type'] as String? ?? '';

    if (!mimeType.startsWith('video/')) {
      throw VideoExtractionException(
        extractorId: id,
        code: VideoExtractionErrorCode.unsupported,
        message: 'Pixeldrain file is not a video: $mimeType',
      );
    }
  }

  Future<Map<String, dynamic>> _getFileInfo(String fileId) async {
    try {
      final response = await dio.get<Map<String, dynamic>>(
        'https://pixeldrain.com/api/file/$fileId/info',
      );

      final data = response.data;

      if (data == null) {
        throw VideoExtractionException(
          extractorId: id,
          code: VideoExtractionErrorCode.parseFailed,
          message: 'Empty Pixeldrain response.',
        );
      }

      return data;
    } on DioException catch (e, s) {
      throw _mapDioException(e, s, fileId);
    }
  }

  String _extractFileId(Uri uri) {
    final segments = uri.pathSegments;

    if (segments.length >= 2 && segments.first == 'u') {
      return segments[1];
    }

    if (segments.length >= 3 && segments[0] == 'api' && segments[1] == 'file') {
      return segments[2];
    }

    throw VideoExtractionException(
      extractorId: id,
      code: VideoExtractionErrorCode.invalidReference,
      message: 'Invalid Pixeldrain URL.',
    );
  }

  VideoExtractionException _mapDioException(
    DioException e,
    StackTrace s,
    String fileId,
  ) {
    final status = e.response?.statusCode;

    if (status == 404) {
      return VideoExtractionException(
        extractorId: id,
        code: VideoExtractionErrorCode.notFound,
        message: 'Pixeldrain file "$fileId" was not found.',
        cause: e,
        stackTrace: s,
      );
    }

    if (status == 403) {
      return VideoExtractionException(
        extractorId: id,
        code: VideoExtractionErrorCode.forbidden,
        message: 'Pixeldrain rejected the request.',
        cause: e,
        stackTrace: s,
      );
    }

    if (status != null && status >= 500) {
      return VideoExtractionException(
        extractorId: id,
        code: VideoExtractionErrorCode.server,
        message: 'Pixeldrain server error.',
        cause: e,
        stackTrace: s,
      );
    }

    return VideoExtractionException(
      extractorId: id,
      code: VideoExtractionErrorCode.network,
      message: 'Failed to contact Pixeldrain.',
      cause: e,
      stackTrace: s,
    );
  }

  String _normalizeHost(String host) {
    return host.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
  }
}
