import 'package:kyounime/core/extensions/extension_service.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:signals/signals.dart';

import 'content_gateway.dart';

/// Loads a title, its episodes/chapters, and media for a selected entry.
final class ContentDetailsController {
  ContentDetailsController({
    required this.extensionId,
    required this.contentId,
    ContentGateway? gateway,
  }) : _gateway =
           gateway ?? ExtensionServiceContentGateway(ExtensionService.instance);

  final String extensionId;
  final String contentId;
  final ContentGateway _gateway;

  final Signal<rust.ExtensionInfo?> extension = signal(null);
  final Signal<rust.ContentDetails?> details = signal(null);
  final Signal<List<rust.Episode>> episodes = signal([]);
  final Signal<rust.Episode?> selectedEpisode = signal(null);
  final Signal<List<rust.MediaSource>> mediaSources = signal([]);
  final Signal<bool> isLoading = signal(false);
  final Signal<bool> isLoadingEpisodes = signal(false);
  final Signal<bool> isLoadingSources = signal(false);
  final Signal<Object?> error = signal(null);
  final Signal<Object?> episodeError = signal(null);
  final Signal<Object?> sourceError = signal(null);

  int _sourceRequestVersion = 0;

  bool get supportsEpisodes =>
      extension.value?.capabilities.contains(rust.CapabilityKind.episodes) ??
      false;

  bool get supportsMedia =>
      extension.value?.capabilities.contains(rust.CapabilityKind.media) ??
      false;

  Future<void> initialize() async {
    isLoading.value = true;
    error.value = null;
    try {
      final installed = await _gateway.listExtensions();
      final matches = installed.where((item) => item.id == extensionId);
      if (matches.isEmpty) {
        throw StateError('Extension "$extensionId" is not installed.');
      }
      final source = matches.first;
      extension.value = source;

      if (!source.capabilities.contains(rust.CapabilityKind.details)) {
        throw StateError('This extension does not provide content details.');
      }

      details.value = await _gateway.fetchDetails(
        extensionId: extensionId,
        contentId: contentId,
      );

      if (source.capabilities.contains(rust.CapabilityKind.episodes)) {
        await loadEpisodes();
      }
    } catch (cause) {
      error.value = cause;
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> loadEpisodes() async {
    if (!supportsEpisodes) return;
    isLoadingEpisodes.value = true;
    episodeError.value = null;
    try {
      episodes.value = List.unmodifiable(
        await _gateway.fetchEpisodes(
          extensionId: extensionId,
          contentId: contentId,
        ),
      );
    } catch (cause) {
      episodeError.value = cause;
    } finally {
      isLoadingEpisodes.value = false;
    }
  }

  Future<void> selectEpisode(rust.Episode episode) async {
    selectedEpisode.value = episode;
    mediaSources.value = [];
    sourceError.value = null;
    final requestVersion = ++_sourceRequestVersion;

    if (!supportsMedia) return;

    isLoadingSources.value = true;
    try {
      final sources = await _gateway.fetchSources(
        extensionId: extensionId,
        contentId: contentId,
        episodeId: episode.id,
      );
      if (requestVersion != _sourceRequestVersion) return;
      mediaSources.value = List.unmodifiable(sources);
    } catch (cause) {
      if (requestVersion == _sourceRequestVersion) sourceError.value = cause;
    } finally {
      if (requestVersion == _sourceRequestVersion) {
        isLoadingSources.value = false;
      }
    }
  }
}
