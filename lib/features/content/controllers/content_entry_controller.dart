import 'package:kyounime/core/extensions/content_failure.dart';
import 'package:kyounime/core/extensions/extension_service.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:signals/signals.dart';

import 'package:kyounime/features/content/data/media_gateway.dart';

/// Owns the media request for one episode or chapter.
///
/// The details page only passes identifiers. Fetching and resolving media
/// happens after the destination page has been opened.
final class ContentEntryController {
  ContentEntryController({
    required this.extensionId,
    required this.contentId,
    required this.episodeId,
    MediaGateway? gateway,
  }) : _gateway =
           gateway ?? ExtensionServiceMediaGateway(ExtensionService.instance);

  final String extensionId;
  final String contentId;
  final String episodeId;
  final MediaGateway _gateway;

  final Signal<List<rust.MediaSource>> sources = signal([]);
  final Signal<bool> isLoading = signal(false);
  final Signal<Object?> error = signal(null);
  final Signal<rust.MediaSource?> selectedSource = signal(null);
  final Signal<bool> isResolving = signal(false);
  final Signal<Object?> resolveError = signal(null);

  int _requestVersion = 0;
  bool _disposed = false;
  String? _sourceName;

  Future<void> initialize() async {
    if (_disposed) return;

    final requestVersion = ++_requestVersion;
    isLoading.value = true;
    error.value = null;
    sources.value = [];
    selectedSource.value = null;
    resolveError.value = null;

    try {
      final extensions = await _gateway.listExtensions();
      if (!_isCurrent(requestVersion)) return;

      final matches = extensions.where((item) => item.id == extensionId);
      if (matches.isEmpty) {
        throw ContentFailure.sourceUnavailable(
          operation: ContentOperation.loadMediaSources,
          sourceId: extensionId,
          message: 'This source is no longer installed. Install it again to continue.',
        );
      }
      _sourceName = matches.first.name;
      if (!matches.first.capabilities.contains(rust.CapabilityKind.media)) {
        throw ContentFailure.sourceUnavailable(
          operation: ContentOperation.loadMediaSources,
          sourceId: extensionId,
          sourceName: _sourceName,
          message: 'This source does not provide media for this content.',
        );
      }

      final result = await _gateway.fetchSources(
        extensionId: extensionId,
        contentId: contentId,
        episodeId: episodeId,
      );
      if (!_isCurrent(requestVersion)) return;

      sources.value = List.unmodifiable(result);
      if (result.isEmpty) {
        throw ContentFailure.sourceUnavailable(
          operation: ContentOperation.loadMediaSources,
          sourceId: extensionId,
          sourceName: _sourceName,
          message: 'This source did not provide any media servers for this entry.',
        );
      }
    } catch (cause) {
      if (_isCurrent(requestVersion)) {
        error.value = ContentFailure.from(
          cause,
          operation: ContentOperation.loadMediaSources,
          sourceId: extensionId,
          sourceName: _sourceName,
        );
      }
    } finally {
      if (_isCurrent(requestVersion)) isLoading.value = false;
    }
  }

  Future<rust.ResolvedMedia?> resolveSource(rust.MediaSource source) async {
    if (_disposed || isResolving.value) return null;

    final requestVersion = ++_requestVersion;
    selectedSource.value = source;
    isResolving.value = true;
    resolveError.value = null;

    try {
      final resolved = await _gateway.resolveMedia(
        extensionId: extensionId,
        source: source,
      );
      if (!_isCurrent(requestVersion)) return null;
      return resolved;
    } catch (cause) {
      if (_isCurrent(requestVersion)) {
        resolveError.value = ContentFailure.from(
          cause,
          operation: ContentOperation.resolveMedia,
          sourceId: extensionId,
          sourceName: _sourceName,
        );
      }
      return null;
    } finally {
      if (_isCurrent(requestVersion)) isResolving.value = false;
    }
  }

  /// Invalidates any in-flight load or resolve without disposing this controller.
  void cancelPendingRequest() {
    if (_disposed) return;
    _requestVersion++;
    isLoading.value = false;
    isResolving.value = false;
  }

  bool _isCurrent(int requestVersion) =>
      !_disposed && requestVersion == _requestVersion;

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _requestVersion++;

    sources.dispose();
    isLoading.dispose();
    error.dispose();
    selectedSource.dispose();
    isResolving.dispose();
    resolveError.dispose();
  }
}
