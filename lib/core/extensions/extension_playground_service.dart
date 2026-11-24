import 'package:kyounime/src/rust/api/types.dart' as rust;

import 'extension_service.dart';
import 'playground/playground_execution.dart';
import 'playground/playground_request.dart';
import 'playground/playground_result.dart';

/// Narrow capability gateway used by the Playground service.
///
/// Keeping this interface separate from the generated FRB API makes the
/// execution service testable without initializing Rust or a Flutter engine.
abstract interface class ExtensionPlaygroundGateway {
  Future<rust.ContentPage> fetchOngoing({
    required String extensionId,
    required int page,
  });

  Future<rust.ContentPage> fetchTrending({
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

  Future<List<rust.Episode>> fetchEpisodes({
    required String extensionId,
    required String contentId,
  });

  Future<List<rust.MediaSource>> fetchMedia({
    required String extensionId,
    required String contentId,
    required String episodeId,
  });
}

/// Production gateway that delegates to the application ExtensionService.
final class ExtensionServicePlaygroundGateway
    implements ExtensionPlaygroundGateway {
  const ExtensionServicePlaygroundGateway(this.extensionService);

  final ExtensionService extensionService;

  @override
  Future<rust.ContentPage> fetchOngoing({
    required String extensionId,
    required int page,
  }) => extensionService.fetchOngoing(extensionId: extensionId, page: page);

  @override
  Future<rust.ContentPage> fetchTrending({
    required String extensionId,
    required int page,
  }) => extensionService.fetchTrending(extensionId: extensionId, page: page);

  @override
  Future<rust.ContentPage> search({
    required String extensionId,
    required String query,
    required int page,
  }) => extensionService.searchExtension(
    extensionId: extensionId,
    query: query,
    page: page,
  );

  @override
  Future<rust.ContentDetails> fetchDetails({
    required String extensionId,
    required String contentId,
  }) => extensionService.fetchDetails(
    extensionId: extensionId,
    contentId: contentId,
  );

  @override
  Future<List<rust.Episode>> fetchEpisodes({
    required String extensionId,
    required String contentId,
  }) => extensionService.fetchEpisodes(
    extensionId: extensionId,
    contentId: contentId,
  );

  @override
  Future<List<rust.MediaSource>> fetchMedia({
    required String extensionId,
    required String contentId,
    required String episodeId,
  }) => extensionService.fetchSources(
    extensionId: extensionId,
    contentId: contentId,
    episodeId: episodeId,
  );
}

/// Executes typed extension requests and records their outcome and duration.
///
/// This service is deliberately independent of Signals and go_router. A
/// feature controller can keep returned [PlaygroundExecution] objects in
/// session-local state for the lifetime of the Playground page.
final class ExtensionPlaygroundService {
  ExtensionPlaygroundService({ExtensionPlaygroundGateway? gateway})
    : _gateway =
          gateway ??
          ExtensionServicePlaygroundGateway(ExtensionService.instance);

  final ExtensionPlaygroundGateway _gateway;

  Future<PlaygroundExecution> execute(PlaygroundRequest request) async {
    final startedAt = DateTime.now();
    final stopwatch = Stopwatch()..start();

    late final PlaygroundOutcome outcome;
    try {
      final data = await _executeRequest(request);
      outcome = PlaygroundSuccess(data);
    } catch (error, stackTrace) {
      outcome = PlaygroundError(error: error, stackTrace: stackTrace);
    } finally {
      stopwatch.stop();
    }

    return PlaygroundExecution(
      request: request,
      startedAt: startedAt,
      duration: stopwatch.elapsed,
      outcome: outcome,
    );
  }

  Future<PlaygroundData> _executeRequest(PlaygroundRequest request) async {
    return switch (request) {
      OngoingRequest(:final extensionId, :final page) => PageData(
        await _gateway.fetchOngoing(extensionId: extensionId, page: page),
      ),
      TrendingRequest(:final extensionId, :final page) => PageData(
        await _gateway.fetchTrending(extensionId: extensionId, page: page),
      ),
      SearchRequest(:final extensionId, :final query, :final page) =>
        PageData(
          await _gateway.search(
            extensionId: extensionId,
            query: query,
            page: page,
          ),
        ),
      DetailsRequest(:final extensionId, :final contentId) => DetailsData(
        await _gateway.fetchDetails(
          extensionId: extensionId,
          contentId: contentId,
        ),
      ),
      EpisodesRequest(:final extensionId, :final contentId) => EpisodesData(
        await _gateway.fetchEpisodes(
          extensionId: extensionId,
          contentId: contentId,
        ),
      ),
      MediaRequest(
        :final extensionId,
        :final contentId,
        :final episodeId,
      ) => MediaData(
        await _gateway.fetchMedia(
          extensionId: extensionId,
          contentId: contentId,
          episodeId: episodeId,
        ),
      ),
    };
  }
}
