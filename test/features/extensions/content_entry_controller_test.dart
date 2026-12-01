import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/features/extensions/shared/content_entry_controller.dart';
import 'package:kyounime/features/extensions/shared/content_gateway.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;

void main() {
  group('ContentEntryController', () {
    late _FakeGateway gateway;
    late ContentEntryController controller;

    setUp(() {
      gateway = _FakeGateway();
      controller = ContentEntryController(
        extensionId: 'alpha',
        contentId: 'frieren',
        episodeId: 'ep-1',
        gateway: gateway,
      );
    });

    test('loads media sources for the requested episode', () async {
      await controller.initialize();

      expect(gateway.sourceRequests, ['ep-1']);
      expect(controller.sources.value.single.url, 'https://cdn.example/video.m3u8');
      expect(controller.error.value, isNull);
      expect(controller.isLoading.value, isFalse);
    });

    test('resolves a selected source into a playable stream', () async {
      await controller.initialize();
      final source = controller.sources.value.single;

      final resolved = await controller.resolveSource(source);

      expect(gateway.resolveRequests, ['https://embed.example/e/1']);
      expect(resolved?.url, 'https://cdn.example/resolved.m3u8');
      expect(resolved?.headers['referer'], 'https://embed.example/');
      expect(controller.resolveError.value, isNull);
      expect(controller.isResolving.value, isFalse);
    });

    test('a failed resolve can be retried', () async {
      await controller.initialize();
      final source = controller.sources.value.single;
      gateway.resolveError = StateError('no stream');

      expect(await controller.resolveSource(source), isNull);
      expect(controller.resolveError.value, isA<StateError>());
      expect(controller.isResolving.value, isFalse);

      gateway.resolveError = null;
      expect(await controller.resolveSource(source), isNotNull);
      expect(controller.resolveError.value, isNull);
    });

    test('reports media source loading errors', () async {
      gateway.sourceError = StateError('Media extraction failed');

      await controller.initialize();

      expect(controller.sources.value, isEmpty);
      expect(controller.error.value, isA<StateError>());
      expect(controller.isLoading.value, isFalse);
    });

    test('rejects extensions without media capability', () async {
      gateway.installed = [
        _extension(capabilities: const [rust.CapabilityKind.details]),
      ];

      await controller.initialize();

      expect(gateway.sourceRequests, isEmpty);
      expect(controller.error.value, isA<StateError>());
    });

    test('reports an empty source list', () async {
      gateway.sources = [];

      await controller.initialize();

      expect(controller.sources.value, isEmpty);
      expect(controller.error.value, isA<StateError>());
    });
  });
}

rust.ExtensionInfo _extension({
  List<rust.CapabilityKind> capabilities = const [
    rust.CapabilityKind.details,
    rust.CapabilityKind.media,
  ],
}) => rust.ExtensionInfo(
  id: 'alpha',
  name: 'Alpha',
  version: '1.0.0',
  contentKinds: const [rust.ContentKind.anime],
  capabilities: capabilities,
  allowedOrigins: const [],
);

final class _FakeGateway implements ContentGateway {
  List<rust.ExtensionInfo> installed = [_extension()];
  Object? sourceError;
  Object? resolveError;
  List<rust.MediaSource> sources = const [
    rust.MediaSource(
      url: 'https://embed.example/e/1',
      label: '1080p',
      headers: {},
    ),
  ];
  final List<String> sourceRequests = [];
  final List<String> resolveRequests = [];

  @override
  Future<List<rust.ExtensionInfo>> listExtensions() async => installed;

  @override
  Future<List<rust.MediaSource>> fetchSources({
    required String extensionId,
    required String contentId,
    required String episodeId,
  }) async {
    sourceRequests.add(episodeId);
    if (sourceError case final error?) throw error;
    return sources;
  }

  @override
  Future<rust.ResolvedMedia> resolveMedia(rust.MediaSource source) async {
    resolveRequests.add(source.url);
    if (resolveError case final error?) throw error;
    return rust.ResolvedMedia(
      url: 'https://cdn.example/resolved.m3u8',
      label: source.label,
      headers: const {'referer': 'https://embed.example/'},
      format: rust.MediaFormat.hls,
    );
  }

  @override
  Future<rust.ContentDetails> fetchDetails({
    required String extensionId,
    required String contentId,
  }) async => const rust.ContentDetails(
    id: 'frieren',
    title: 'Frieren',
    description: 'An elf mage.',
    status: 'Completed',
    genres: ['Adventure', 'Fantasy'],
    episodes: [rust.Episode(id: 'ep-1', title: 'Episode 1', number: 1)],
  );

  @override
  Future<rust.ContentPage> fetchOngoing({
    required String extensionId,
    required int page,
  }) async => const rust.ContentPage(items: [], hasNext: false);

  @override
  Future<rust.ContentPage> fetchTrending({
    required String extensionId,
    required int page,
  }) async => const rust.ContentPage(items: [], hasNext: false);

  @override
  Future<rust.ContentPage> search({
    required String extensionId,
    required String query,
    required int page,
  }) async => const rust.ContentPage(items: [], hasNext: false);
}
