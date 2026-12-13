import 'package:kyounime/core/extensions/extension_service.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;

/// Feature-facing boundary for querying installed content sources.
abstract interface class ContentGateway {
  Future<List<rust.ExtensionInfo>> listExtensions();

  Future<rust.ContentPage> fetchOngoing({
    required String extensionId,
    required int page,
  });

  Future<rust.ContentPage> fetchComplete({
    required String extensionId,
    required int page,
  });

  Future<rust.ContentPage> fetchTrending({
    required String extensionId,
    required int page,
  });

  Future<rust.ContentPage> fetchUpcoming({
    required String extensionId,
    required int page,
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
  Future<List<rust.ExtensionInfo>> listExtensions() async {
    await service.initialize();
    return service.listExtensions();
  }

  @override
  Future<rust.ContentPage> fetchOngoing({
    required String extensionId,
    required int page,
  }) => service.fetchOngoing(extensionId: extensionId, page: page);

  @override
  Future<rust.ContentPage> fetchComplete({
    required String extensionId,
    required int page,
  }) => service.fetchComplete(extensionId: extensionId, page: page);

  @override
  Future<rust.ContentPage> fetchTrending({
    required String extensionId,
    required int page,
  }) => service.fetchTrending(extensionId: extensionId, page: page);

  @override
  Future<rust.ContentPage> fetchUpcoming({
    required String extensionId,
    required int page,
  }) => service.fetchUpcoming(extensionId: extensionId, page: page);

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
