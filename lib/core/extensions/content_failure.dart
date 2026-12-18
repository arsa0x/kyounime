import 'dart:async';
import 'dart:io';

import 'package:kyounime/core/extensions/extension_failure.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;

/// Broad failure classes that are safe to present in the UI.
enum ContentFailureCategory { extension, network, parsing, application }

/// The operation that was being performed when content loading failed.
enum ContentOperation {
  loadSection,
  search,
  loadDetails,
  loadMediaSources,
  resolveMedia,
}

extension ContentOperationLabel on ContentOperation {
  String get label => switch (this) {
    ContentOperation.loadSection => 'load section',
    ContentOperation.search => 'search',
    ContentOperation.loadDetails => 'load details',
    ContentOperation.loadMediaSources => 'load media sources',
    ContentOperation.resolveMedia => 'resolve media',
  };
}

/// A normalized failure for content and source flows.
///
/// [message] is suitable for users. [technicalMessage] is retained separately
/// for diagnostics and must not be rendered as ordinary UI copy.
final class ContentFailure implements Exception {
  const ContentFailure({
    required this.category,
    required this.operation,
    required this.message,
    required this.retryable,
    this.sourceId,
    this.sourceName,
    this.technicalMessage,
  });

  factory ContentFailure.sourceUnavailable({
    required ContentOperation operation,
    required String sourceId,
    required String message,
    String? sourceName,
  }) => ContentFailure(
    category: ContentFailureCategory.extension,
    operation: operation,
    message: message,
    retryable: false,
    sourceId: sourceId,
    sourceName: sourceName,
  );

  factory ContentFailure.from(
    Object cause, {
    required ContentOperation operation,
    String? sourceId,
    String? sourceName,
  }) {
    if (cause is ContentFailure) return cause;

    final extensionFailure = cause is ExtensionFailure ? cause : null;
    final kind = extensionFailure?.kind;
    final resolvedSourceId = sourceId ?? extensionFailure?.extensionId;

    final category = switch (kind) {
      rust.ErrorKind.network => ContentFailureCategory.network,
      rust.ErrorKind.invalidResult => ContentFailureCategory.parsing,
      rust.ErrorKind.notInitialized ||
      rust.ErrorKind.io => ContentFailureCategory.application,
      rust.ErrorKind.timeout ||
      rust.ErrorKind.workerStopped => ContentFailureCategory.extension,
      rust.ErrorKind.mediaResolve => ContentFailureCategory.network,
      _ when extensionFailure != null => ContentFailureCategory.extension,
      _ when cause is SocketException ||
          cause is HttpException ||
          cause is TimeoutException => ContentFailureCategory.network,
      _ when cause is FormatException => ContentFailureCategory.parsing,
      _ => ContentFailureCategory.application,
    };

    final retryable = switch (kind) {
      rust.ErrorKind.timeout ||
      rust.ErrorKind.workerStopped ||
      rust.ErrorKind.network ||
      rust.ErrorKind.mediaResolve ||
      rust.ErrorKind.io ||
      rust.ErrorKind.notInitialized => true,
      rust.ErrorKind.script ||
      rust.ErrorKind.invalidResult ||
      rust.ErrorKind.invalidManifest ||
      rust.ErrorKind.invalidPackage ||
      rust.ErrorKind.unsupported ||
      rust.ErrorKind.notFound ||
      rust.ErrorKind.disabled ||
      rust.ErrorKind.missingExport ||
      rust.ErrorKind.incompatible ||
      rust.ErrorKind.unsupportedMedia ||
      rust.ErrorKind.invalidCatalog ||
      rust.ErrorKind.checksumMismatch => false,
      _ when cause is SocketException ||
          cause is HttpException ||
          cause is TimeoutException => true,
      _ when cause is FormatException => false,
      _ => true,
    };

    final message = switch (kind) {
      rust.ErrorKind.notFound =>
        'This source is no longer installed. Install it again to continue.',
      rust.ErrorKind.disabled =>
        'This source is disabled. Enable it in Extensions to continue.',
      rust.ErrorKind.unsupported =>
        'This source does not support the requested content or action.',
      rust.ErrorKind.timeout =>
        'This source took too long to respond. Try again.',
      rust.ErrorKind.workerStopped =>
        'This source stopped unexpectedly. Try again.',
      rust.ErrorKind.script =>
        'This source failed while processing the request. It may need an update.',
      rust.ErrorKind.invalidManifest ||
      rust.ErrorKind.invalidPackage ||
      rust.ErrorKind.missingExport =>
        'This extension could not be loaded correctly. Reinstall or update it.',
      rust.ErrorKind.incompatible =>
        'This extension requires a newer app version. Update the app or choose another source.',
      rust.ErrorKind.unsupportedMedia =>
        'This media server is not supported. Choose another server.',
      rust.ErrorKind.mediaResolve =>
        'The selected media server could not be resolved. Choose another server or try again.',
      _ => switch (category) {
        ContentFailureCategory.extension =>
          'This source could not provide the requested content. It may be outdated or unavailable.',
        ContentFailureCategory.network =>
          'Could not reach the source. Check your connection and try again.',
        ContentFailureCategory.parsing =>
          'The source returned data that could not be read. The extension may need an update.',
        ContentFailureCategory.application =>
          'Something went wrong in the app while loading this content. Please try again.',
      },
    };

    return ContentFailure(
      category: category,
      operation: operation,
      message: message,
      retryable: retryable,
      sourceId: resolvedSourceId,
      sourceName: sourceName,
      technicalMessage: extensionFailure?.message ?? cause.toString(),
    );
  }

  final ContentFailureCategory category;
  final ContentOperation operation;
  final String message;
  final bool retryable;
  final String? sourceId;
  final String? sourceName;
  final String? technicalMessage;

  String get sourceLabel => sourceName ?? sourceId ?? 'Unknown source';

  /// Compact diagnostic context without a stack trace.
  String get diagnosticSummary {
    final source = sourceId == null ? '' : ' source=$sourceId';
    final details = technicalMessage;
    return '${operation.label} failed (${category.name})$source'
        '${details == null || details.isEmpty ? '' : ': $details'}';
  }

  @override
  String toString() => message;
}
