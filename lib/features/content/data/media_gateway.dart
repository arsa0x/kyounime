import 'package:kyounime/core/extensions/extension_service.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;

/// Boundary for discovering and resolving episode/chapter media.
abstract interface class MediaGateway {
  Future<List<rust.ExtensionInfo>> listExtensions();

  Future<List<rust.MediaSource>> fetchSources({
    required String extensionId,
    required String contentId,
    required String episodeId,
  });

  Future<rust.ResolvedMedia> resolveMedia({
    required String extensionId,
    required rust.MediaSource source,
  });
}

/// Keeps media-related FRB calls behind the core service boundary.
final class ExtensionServiceMediaGateway implements MediaGateway {
  const ExtensionServiceMediaGateway(this.service);

  final ExtensionService service;

  @override
  Future<List<rust.ExtensionInfo>> listExtensions() async {
    await service.initialize();
    return service.listExtensions();
  }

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
  Future<rust.ResolvedMedia> resolveMedia({
    required String extensionId,
    required rust.MediaSource source,
  }) => service.resolveMedia(extensionId: extensionId, source: source);
}
