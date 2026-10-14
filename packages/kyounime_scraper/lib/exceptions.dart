abstract class ProviderException implements Exception {
  final String message;

  const ProviderException(this.message);
}

class NetworkException extends ProviderException {
  const NetworkException(super.message);
}

class ParsingException extends ProviderException {
  const ParsingException(super.message);
}

class SourceUnavailableException extends ProviderException {
  const SourceUnavailableException(super.message);
}

enum VideoExtractionErrorCode {
  invalidReference,
  notFound,
  unauthorized,
  forbidden,
  rateLimited,
  blocked,
  parseFailed,
  network,
  server,
  unsupported,
  noExtractor,
  allExtractorsFailed,
}

class VideoExtractionException implements Exception {
  final String extractorId;
  final VideoExtractionErrorCode code;
  final String message;
  final Object? cause;
  final StackTrace? stackTrace;

  const VideoExtractionException({
    required this.extractorId,
    required this.code,
    required this.message,
    this.cause,
    this.stackTrace,
  });

  bool get canFallback {
    switch (code) {
      case VideoExtractionErrorCode.invalidReference:
      case VideoExtractionErrorCode.unauthorized:
        return false;

      case VideoExtractionErrorCode.notFound:
      case VideoExtractionErrorCode.forbidden:
      case VideoExtractionErrorCode.rateLimited:
      case VideoExtractionErrorCode.blocked:
      case VideoExtractionErrorCode.parseFailed:
      case VideoExtractionErrorCode.network:
      case VideoExtractionErrorCode.server:
      case VideoExtractionErrorCode.unsupported:
        return true;

      case VideoExtractionErrorCode.noExtractor:
      case VideoExtractionErrorCode.allExtractorsFailed:
        return false;
    }
  }

  @override
  String toString() {
    return 'VideoExtractionException('
        'extractor: $extractorId, '
        'code: $code, '
        'message: $message'
        ')';
  }
}
