import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/pages/extension/content_details_controller.dart';
import 'package:kyounime/pages/extension/content_gateway.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;

void main() {
  group('ContentDetailsController', () {
    late _FakeGateway gateway;
    late ContentDetailsController controller;

    setUp(() {
      gateway = _FakeGateway();
      controller = ContentDetailsController(
        extensionId: 'alpha',
        contentId: 'frieren',
        gateway: gateway,
      );
    });

    test('loads details and episodes for a supported extension', () async {
      await controller.initialize();

      expect(controller.details.value?.title, 'Frieren');
      expect(controller.episodes.value.map((episode) => episode.id), ['ep-1']);
      expect(gateway.detailsRequests, 1);
      expect(gateway.episodeRequests, 1);
      expect(controller.error.value, isNull);
    });

    test('loads media sources when an episode is selected', () async {
      await controller.initialize();
      await controller.selectEpisode(gateway.episode);

      expect(gateway.sourceRequests, ['ep-1']);
      expect(controller.selectedEpisode.value?.id, 'ep-1');
      expect(controller.mediaSources.value.single.url, 'https://cdn.example/video.m3u8');
    });

    test('does not call episode or media APIs when unsupported', () async {
      gateway.installed = [
        _extension(capabilities: const [rust.CapabilityKind.details]),
      ];

      await controller.initialize();
      await controller.selectEpisode(gateway.episode);

      expect(controller.details.value?.title, 'Frieren');
      expect(gateway.episodeRequests, 0);
      expect(gateway.sourceRequests, isEmpty);
      expect(controller.supportsEpisodes, isFalse);
      expect(controller.supportsMedia, isFalse);
    });

    test('reports missing details capability', () async {
      gateway.installed = [
        _extension(capabilities: const [rust.CapabilityKind.episodes]),
      ];

      await controller.initialize();

      expect(controller.details.value, isNull);
      expect(controller.error.value, isA<StateError>());
      expect(gateway.detailsRequests, 0);
    });

    test('captures media source errors', () async {
      await controller.initialize();
      gateway.sourceError = StateError('Media extraction failed');

      await controller.selectEpisode(gateway.episode);

      expect(controller.sourceError.value, isA<StateError>());
      expect(controller.isLoadingSources.value, isFalse);
    });
  });
}

rust.ExtensionInfo _extension({
  List<rust.CapabilityKind> capabilities = const [
    rust.CapabilityKind.details,
    rust.CapabilityKind.episodes,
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
  int detailsRequests = 0;
  int episodeRequests = 0;
  final List<String> sourceRequests = [];
  Object? sourceError;

  rust.Episode get episode =>
      const rust.Episode(id: 'ep-1', title: 'Episode 1', number: 1);

  @override
  Future<List<rust.ExtensionInfo>> listExtensions() async => installed;

  @override
  Future<rust.ContentDetails> fetchDetails({
    required String extensionId,
    required String contentId,
  }) async {
    detailsRequests++;
    return const rust.ContentDetails(
      id: 'frieren',
      title: 'Frieren',
      description: 'An elf mage.',
      status: 'Completed',
      genres: ['Adventure', 'Fantasy'],
    );
  }

  @override
  Future<List<rust.Episode>> fetchEpisodes({
    required String extensionId,
    required String contentId,
  }) async {
    episodeRequests++;
    return [episode];
  }

  @override
  Future<List<rust.MediaSource>> fetchSources({
    required String extensionId,
    required String contentId,
    required String episodeId,
  }) async {
    sourceRequests.add(episodeId);
    if (sourceError case final error?) throw error;
    return const [
      rust.MediaSource(
        url: 'https://cdn.example/video.m3u8',
        label: '1080p',
        headers: {},
      ),
    ];
  }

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
