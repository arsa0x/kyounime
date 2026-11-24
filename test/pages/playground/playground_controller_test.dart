import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/core/extensions/extension_playground_service.dart';
import 'package:kyounime/core/extensions/playground/playground_request.dart';
import 'package:kyounime/pages/playground/playground_controller.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;

void main() {
  group('ExtensionPlaygroundController', () {
    late _FakeCatalog catalog;
    late _FakeGateway gateway;
    late ExtensionPlaygroundController controller;

    setUp(() {
      catalog = _FakeCatalog([
        _extension(
          id: 'anime-source',
          capabilities: [
            rust.CapabilityKind.ongoing,
            rust.CapabilityKind.search,
            rust.CapabilityKind.details,
          ],
        ),
        _extension(
          id: 'manga-source',
          contentKinds: [rust.ContentKind.manga],
          capabilities: [
            rust.CapabilityKind.trending,
            rust.CapabilityKind.search,
          ],
        ),
      ]);
      gateway = _FakeGateway();
      controller = ExtensionPlaygroundController(
        catalog: catalog,
        playgroundService: ExtensionPlaygroundService(gateway: gateway),
      );
    });

    test(
      'loads extensions and selects the first available extension',
      () async {
        await controller.loadExtensions();

        expect(controller.extensions.value, hasLength(2));
        expect(controller.selectedExtensionId.value, 'anime-source');
        expect(controller.selectedExtension?.name, 'anime-source');
        expect(
          controller.selectedCapability.value,
          rust.CapabilityKind.ongoing,
        );
        expect(controller.isLoading.value, isFalse);
        expect(controller.loadError.value, isNull);
      },
    );

    test('shares concurrent extension loading calls', () async {
      final completer = Completer<List<rust.ExtensionInfo>>();
      catalog.completer = completer;

      final first = controller.loadExtensions();
      final second = controller.loadExtensions();

      expect(identical(first, second), isTrue);
      expect(controller.isLoading.value, isTrue);
      expect(catalog.calls, 1);

      completer.complete(catalog.extensions);
      await Future.wait([first, second]);

      expect(controller.isLoading.value, isFalse);
      expect(controller.extensions.value, hasLength(2));
    });

    test('preserves selection when refreshing the extension list', () async {
      await controller.loadExtensions();
      controller.selectExtension('manga-source');

      await controller.loadExtensions();

      expect(controller.selectedExtensionId.value, 'manga-source');
      expect(controller.selectedCapability.value, rust.CapabilityKind.trending);
    });

    test(
      'moves selection to the first extension when selected one disappears',
      () async {
        await controller.loadExtensions();
        controller.selectExtension('manga-source');
        catalog.extensions = [catalog.extensions.first];

        await controller.loadExtensions();

        expect(controller.selectedExtensionId.value, 'anime-source');
      },
    );

    test('selects only capabilities supported by current extension', () async {
      await controller.loadExtensions();

      controller.selectCapability(rust.CapabilityKind.search);
      expect(controller.selectedCapability.value, rust.CapabilityKind.search);

      controller.selectCapability(rust.CapabilityKind.media);
      expect(controller.selectedCapability.value, rust.CapabilityKind.search);

      controller.selectExtension('manga-source');
      expect(controller.selectedCapability.value, rust.CapabilityKind.search);
      controller.selectCapability(rust.CapabilityKind.trending);
      expect(controller.selectedCapability.value, rust.CapabilityKind.trending);
    });

    test('clears selection when an unknown extension ID is selected', () async {
      await controller.loadExtensions();

      controller.selectExtension('not-installed');

      expect(controller.selectedExtensionId.value, isNull);
      expect(controller.selectedExtension, isNull);
      expect(controller.selectedCapability.value, isNull);
      expect(controller.availableCapabilities, isEmpty);
    });

    test('uses no capability when selected extension has none', () async {
      catalog.extensions = [_extension(id: 'empty-source', capabilities: [])];

      await controller.loadExtensions();

      expect(controller.selectedExtensionId.value, 'empty-source');
      expect(controller.selectedCapability.value, isNull);
      expect(controller.availableCapabilities, isEmpty);
    });

    test('captures catalog errors and resets loading state', () async {
      final failure = StateError('catalog unavailable');
      catalog.error = failure;

      await controller.loadExtensions();

      expect(identical(controller.loadError.value, failure), isTrue);
      expect(controller.isLoading.value, isFalse);
      expect(controller.extensions.value, isEmpty);
    });

    test('executes request and stores newest execution first', () async {
      await controller.loadExtensions();

      final first = await controller.execute(
        const OngoingRequest(extensionId: 'anime-source', page: 1),
      );
      final second = await controller.execute(
        const SearchRequest(
          extensionId: 'anime-source',
          query: 'frieren',
          page: 1,
        ),
      );

      expect(first, isNotNull);
      expect(second, isNotNull);
      expect(controller.history.value, [second, first]);
      expect(controller.latestExecution, same(second));
      expect(controller.isExecuting.value, isFalse);
      expect(gateway.calls, [
        'ongoing:anime-source:1',
        'search:anime-source:frieren:1',
      ]);
    });

    test('keeps failed executions in history', () async {
      gateway.error = StateError('request failed');

      final execution = await controller.execute(
        const OngoingRequest(extensionId: 'anime-source', page: 1),
      );

      expect(execution, isNotNull);
      expect(execution!.failed, isTrue);
      expect(controller.history.value, [execution]);
      expect(controller.latestExecution, same(execution));
      expect(controller.isExecuting.value, isFalse);
    });

    test('rejects concurrent execution while a request is running', () async {
      final completer = Completer<rust.ContentPage>();
      gateway.ongoingCompleter = completer;

      final firstFuture = controller.execute(
        const OngoingRequest(extensionId: 'anime-source', page: 1),
      );
      await Future<void>.delayed(Duration.zero);

      final second = await controller.execute(
        const OngoingRequest(extensionId: 'anime-source', page: 2),
      );

      expect(controller.isExecuting.value, isTrue);
      expect(second, isNull);
      expect(gateway.calls, ['ongoing:anime-source:1']);

      completer.complete(const rust.ContentPage(items: [], hasNext: false));
      final first = await firstFuture;

      expect(first, isNotNull);
      expect(controller.history.value, [first]);
      expect(controller.isExecuting.value, isFalse);
    });

    test('clears session history', () async {
      await controller.execute(
        const OngoingRequest(extensionId: 'anime-source', page: 1),
      );

      controller.clearHistory();

      expect(controller.history.value, isEmpty);
      expect(controller.latestExecution, isNull);
    });
  });
}

rust.ExtensionInfo _extension({
  required String id,
  List<rust.ContentKind> contentKinds = const [rust.ContentKind.anime],
  required List<rust.CapabilityKind> capabilities,
}) {
  return rust.ExtensionInfo(
    id: id,
    name: id,
    version: '1.0.0',
    contentKinds: contentKinds,
    capabilities: capabilities,
    allowedOrigins: const [],
  );
}

final class _FakeCatalog implements PlaygroundExtensionCatalog {
  _FakeCatalog(this.extensions);

  List<rust.ExtensionInfo> extensions;
  Object? error;
  Completer<List<rust.ExtensionInfo>>? completer;
  int calls = 0;

  @override
  Future<List<rust.ExtensionInfo>> listExtensions() async {
    calls++;
    final pending = completer;
    if (pending != null) return pending.future;
    final failure = error;
    if (failure != null) throw failure;
    return extensions;
  }
}

final class _FakeGateway implements ExtensionPlaygroundGateway {
  final calls = <String>[];
  Object? error;
  Completer<rust.ContentPage>? ongoingCompleter;

  void _throwIfConfigured() {
    final failure = error;
    if (failure != null) throw failure;
  }

  rust.ContentPage _page() => const rust.ContentPage(items: [], hasNext: false);

  @override
  Future<rust.ContentPage> fetchOngoing({
    required String extensionId,
    required int page,
  }) async {
    calls.add('ongoing:$extensionId:$page');
    final completer = ongoingCompleter;
    if (completer != null) return completer.future;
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
      rust.MediaSource(url: 'https://example.test/video', headers: {}),
    ];
  }
}
