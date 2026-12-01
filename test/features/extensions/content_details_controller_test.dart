import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/features/extensions/details/content_details_controller.dart';
import 'package:kyounime/features/extensions/shared/content_gateway.dart';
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
      expect(controller.details.value?.episodes.map((episode) => episode.id), [
        'ep-1',
      ]);
      expect(gateway.detailsRequests, 1);
      expect(gateway.sourceRequests, isEmpty);
      expect(controller.error.value, isNull);
    });

    test('does not call details API without details capability', () async {
      gateway.installed = [
        _extension(capabilities: const [rust.CapabilityKind.media]),
      ];

      await controller.initialize();

      expect(controller.details.value, isNull);
      expect(controller.error.value, isA<StateError>());
      expect(gateway.detailsRequests, 0);
    });

    test('reports an extension that is not installed', () async {
      gateway.installed = [];

      await controller.initialize();

      expect(controller.details.value, isNull);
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
  int detailsRequests = 0;
  final List<String> sourceRequests = [];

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
      episodes: [rust.Episode(id: 'ep-1', title: 'Episode 1', number: 1)],
    );
  }

  @override
  Future<List<rust.MediaSource>> fetchSources({
    required String extensionId,
    required String contentId,
    required String episodeId,
  }) async {
    sourceRequests.add(episodeId);
    return const [];
  }

  @override
  Future<rust.ResolvedMedia> resolveMedia(rust.MediaSource source) async =>
      rust.ResolvedMedia(
        url: 'https://cdn.example/resolved.m3u8',
        label: source.label,
        headers: const {},
        format: rust.MediaFormat.hls,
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
