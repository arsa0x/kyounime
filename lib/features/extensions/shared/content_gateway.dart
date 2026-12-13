import 'package:kyounime/core/extensions/extension_service.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;

/// Feature-facing boundary for querying installed content sources.
abstract interface class ContentGateway {
  Future<List<rust.ExtensionInfo>> listExtensions();

  Future<rust.ContentPage> fetchSection({
    required String extensionId,
    required rust.ContentKind contentKind,
    required rust.CapabilityKind capability,
    int page = 1,
  });

  Future<rust.ContentPage> search({
    required String extensionId,
    required String query,
    required int page,
  });

  Future<rust.ContentDetails> fetchDetails({
    required String extensionId,
    required String contentId,
  });

  Future<List<rust.MediaSource>> fetchSources({
    required String extensionId,
    required String contentId,
    required String episodeId,
  });

  /// Resolves a source returned by [fetchSources] into a playable stream.
  Future<rust.ResolvedMedia> resolveMedia(rust.MediaSource source);
}

/// Keeps generated FRB calls behind the core service boundary.
final class ExtensionServiceContentGateway implements ContentGateway {
  const ExtensionServiceContentGateway(this.service);

  final ExtensionService service;

  @override
  Future<rust.ContentPage> fetchSection({
    required String extensionId,
    required rust.ContentKind contentKind,
    required rust.CapabilityKind capability,
    int page = 1,
  }) {
    return switch (capability) {
      rust.CapabilityKind.trending => service.fetchTrending(
        extensionId: extensionId,
        page: page,
      ),
      rust.CapabilityKind.ongoing => service.fetchOngoing(
        extensionId: extensionId,
        page: page,
      ),
      rust.CapabilityKind.complete => service.fetchComplete(
        extensionId: extensionId,
        page: page,
      ),
      rust.CapabilityKind.upcoming => service.fetchUpcoming(
        extensionId: extensionId,
        page: page,
      ),
      _ => throw UnsupportedError(
        'Unsupported section capability: $capability',
      ),
    };
  }

  @override
  Future<List<rust.ExtensionInfo>> listExtensions() async {
    await service.initialize();
    return service.listExtensions();
  }

  @override
  Future<rust.ContentPage> search({
    required String extensionId,
    required String query,
    required int page,
  }) => service.searchExtension(
    extensionId: extensionId,
    query: query,
    page: page,
  );

  @override
  Future<rust.ContentDetails> fetchDetails({
    required String extensionId,
    required String contentId,
  }) => service.fetchDetails(extensionId: extensionId, contentId: contentId);

  @override
  Future<List<rust.MediaSource>> fetchSources({
    required String extensionId,
    required String contentId,
    required String episodeId,
  }) => service.fetchSources(
    extensionId: extensionId,
    contentId: contentId,
    episodeId: episodeId,
  );

  @override
  Future<rust.ResolvedMedia> resolveMedia(rust.MediaSource source) =>
      service.resolveMedia(source);
}
