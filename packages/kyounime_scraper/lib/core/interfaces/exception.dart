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
