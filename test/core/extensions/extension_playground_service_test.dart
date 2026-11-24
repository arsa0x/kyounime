import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/core/extensions/extension_failure.dart';
import 'package:kyounime/core/extensions/extension_playground_service.dart';
import 'package:kyounime/core/extensions/playground/playground_execution.dart';
import 'package:kyounime/core/extensions/playground/playground_request.dart';
import 'package:kyounime/core/extensions/playground/playground_result.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;

void main() {
  group('ExtensionPlaygroundService', () {
    late _FakeGateway gateway;
    late ExtensionPlaygroundService service;

    setUp(() {
      gateway = _FakeGateway();
      service = ExtensionPlaygroundService(gateway: gateway);
    });

    test('dispatches ongoing and trending requests to page data', () async {
      final ongoing = await service.execute(
        const OngoingRequest(extensionId: 'demo', page: 2),
      );
      final trending = await service.execute(
        const TrendingRequest(extensionId: 'demo', page: 3),
      );

      expect(ongoing.outcome, isA<PlaygroundSuccess>());
      expect(
        (ongoing.outcome as PlaygroundSuccess).data,
        isA<PageData>(),
      );
      expect(gateway.calls, contains('ongoing:demo:2'));

      expect(trending.outcome, isA<PlaygroundSuccess>());
      expect(
        (trending.outcome as PlaygroundSuccess).data,
        isA<PageData>(),
      );
      expect(gateway.calls, contains('trending:demo:3'));
    });

    test('dispatches search with query and page', () async {
      final execution = await service.execute(
        const SearchRequest(
          extensionId: 'demo',
          query: 'frieren',
          page: 4,
        ),
      );

      expect(execution.outcome, isA<PlaygroundSuccess>());
      expect(gateway.calls, contains('search:demo:frieren:4'));
    });

    test('dispatches details and preserves typed result', () async {
      final execution = await service.execute(
        const DetailsRequest(extensionId: 'demo', contentId: 'title-1'),
      );

      expect(execution.outcome, isA<PlaygroundSuccess>());
      final data = (execution.outcome as PlaygroundSuccess).data;
      expect(data, isA<DetailsData>());
      expect((data as DetailsData).value.id, 'title-1');
      expect(gateway.calls, contains('details:demo:title-1'));
    });

    test('dispatches episodes and preserves typed result', () async {
      final execution = await service.execute(
        const EpisodesRequest(extensionId: 'demo', contentId: 'title-1'),
      );

      expect(execution.outcome, isA<PlaygroundSuccess>());
      final data = (execution.outcome as PlaygroundSuccess).data;
      expect(data, isA<EpisodesData>());
      expect((data as EpisodesData).value.single.id, 'episode-1');
      expect(gateway.calls, contains('episodes:demo:title-1'));
    });

    test('dispatches media and preserves typed result', () async {
      final execution = await service.execute(
        const MediaRequest(
          extensionId: 'demo',
          contentId: 'title-1',
          episodeId: 'episode-1',
        ),
      );

      expect(execution.outcome, isA<PlaygroundSuccess>());
      final data = (execution.outcome as PlaygroundSuccess).data;
      expect(data, isA<MediaData>());
      expect((data as MediaData).value.single.url, 'https://example.test/video');
      expect(gateway.calls, contains('media:demo:title-1:episode-1'));
    });

    test('captures ExtensionFailure as a PlaygroundError outcome', () async {
      final failure = ExtensionFailure(
        kind: rust.ErrorKind.timeout,
        message: 'Extension call timed out.',
        extensionId: 'demo',
      );
      gateway.error = failure;

      final execution = await service.execute(
        const OngoingRequest(extensionId: 'demo', page: 1),
      );

      expect(execution.outcome, isA<PlaygroundError>());
      final outcome = execution.outcome as PlaygroundError;
      expect(identical(outcome.error, failure), isTrue);
      expect(outcome.error, isA<ExtensionFailure>());
      expect(outcome.stackTrace, isA<StackTrace>());
      expect(execution.failed, isTrue);
      expect(execution.succeeded, isFalse);
    });

    test('captures unexpected Dart errors without losing the original object',
        () async {
      final failure = StateError('unexpected failure');
      gateway.error = failure;

      final execution = await service.execute(
        const DetailsRequest(extensionId: 'demo', contentId: 'title-1'),
      );

      expect(execution.outcome, isA<PlaygroundError>());
      expect(
        identical((execution.outcome as PlaygroundError).error, failure),
        isTrue,
      );
    });

    test('records request, start time, and execution duration', () async {
      final before = DateTime.now();
      final request = const OngoingRequest(extensionId: 'demo', page: 1);

      final execution = await service.execute(request);

      expect(identical(execution.request, request), isTrue);
      expect(
        execution.startedAt.isBefore(before.add(const Duration(seconds: 1))),
        isTrue,
      );
      expect(execution.duration, isA<Duration>());
      expect(execution.duration.isNegative, isFalse);
      expect(execution.succeeded, isTrue);
    });
  });
}

final class _FakeGateway implements ExtensionPlaygroundGateway {
  final calls = <String>[];
  Object? error;

  void _throwIfConfigured() {
    final failure = error;
    if (failure != null) throw failure;
  }

  rust.ContentPage _page() => const rust.ContentPage(
    items: [],
    hasNext: false,
  );

  @override
  Future<rust.ContentPage> fetchOngoing({
    required String extensionId,
    required int page,
  }) async {
    calls.add('ongoing:$extensionId:$page');
    _throwIfConfigured();
    return _page();
  }

  @override
  Future<rust.ContentPage> fetchTrending({
    required String extensionId,
    required int page,
  }) async {
    calls.add('trending:$extensionId:$page');
    _throwIfConfigured();
    return _page();
  }

  @override
  Future<rust.ContentPage> search({
    required String extensionId,
    required String query,
    required int page,
  }) async {
    calls.add('search:$extensionId:$query:$page');
    _throwIfConfigured();
    return _page();
  }

  @override
  Future<rust.ContentDetails> fetchDetails({
    required String extensionId,
    required String contentId,
  }) async {
    calls.add('details:$extensionId:$contentId');
    _throwIfConfigured();
    return rust.ContentDetails(
      id: contentId,
      title: 'Example title',
      genres: const [],
    );
  }

  @override
  Future<List<rust.Episode>> fetchEpisodes({
    required String extensionId,
    required String contentId,
  }) async {
    calls.add('episodes:$extensionId:$contentId');
    _throwIfConfigured();
    return const [rust.Episode(id: 'episode-1')];
  }

  @override
  Future<List<rust.MediaSource>> fetchMedia({
    required String extensionId,
    required String contentId,
    required String episodeId,
  }) async {
    calls.add('media:$extensionId:$contentId:$episodeId');
    _throwIfConfigured();
    return const [
      rust.MediaSource(
        url: 'https://example.test/video',
        headers: {},
      ),
    ];
  }
}
