import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/features/anime/anime_controller.dart';
import 'package:kyounime/features/extensions/shared/content_gateway.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;

void main() {
  group('AnimeController', () {
    late _FakeGateway gateway;
    late AnimeController controller;

    setUp(() {
      gateway = _FakeGateway();
      controller = AnimeController(gateway: gateway);
    });

    test('loads trending entries from all installed anime sources', () async {
      await controller.initialize();

      expect(controller.trending.items.value, hasLength(2));
      expect(
        controller.trending.items.value.map((entry) => entry.extension.id),
        ['alpha', 'beta'],
      );
      expect(gateway.trendingCalls, ['alpha', 'beta']);
    });

    test(
      'ongoing filter only queries sources with ongoing capability',
      () async {
        await controller.initialize();

        expect(gateway.ongoingCalls, ['alpha']);
        expect(controller.ongoing.items.value.single.extension.id, 'alpha');
      },
    );

    test('source selection limits the listing to that source', () async {
      await controller.initialize();
      await controller.trending.selectSource('beta');

      expect(gateway.trendingCalls, ['alpha', 'beta', 'beta']);
      expect(controller.trending.items.value.single.extension.id, 'beta');
    });

    test('search only calls sources that declare search capability', () async {
      await controller.initialize();
      await controller.search('  frieren  ');

      expect(gateway.searchCalls, ['alpha']);
      expect(controller.searchQuery.value, 'frieren');
      expect(controller.items.value.single.content.title, 'frieren');
    });

    test('filters out extensions that do not provide anime', () async {
      await controller.initialize();

      expect(
        controller.items.value.any((entry) => entry.extension.id == 'manga'),
        isFalse,
      );
    });
  });
}

final class _FakeGateway implements ContentGateway {
  final trendingCalls = <String>[];
  final ongoingCalls = <String>[];
  final searchCalls = <String>[];

  final installed = [
    _extension('alpha', [
      rust.CapabilityKind.trending,
      rust.CapabilityKind.ongoing,
      rust.CapabilityKind.search,
    ]),
    _extension('beta', [rust.CapabilityKind.trending]),
    _extension(
      'manga',
      [rust.CapabilityKind.trending],
      kinds: const [rust.ContentKind.manga],
    ),
  ];

  @override
  Future<List<rust.ExtensionInfo>> listExtensions() async => installed;

  @override
  Future<rust.ContentPage> fetchTrending({
    required String extensionId,
    required int page,
  }) async {
    trendingCalls.add(extensionId);
    return _page(extensionId);
  }

  @override
  Future<rust.ContentPage> fetchOngoing({
    required String extensionId,
    required int page,
  }) async {
    ongoingCalls.add(extensionId);
    return _page('ongoing-$extensionId');
  }

  @override
  Future<rust.ContentPage> search({
    required String extensionId,
    required String query,
    required int page,
  }) async {
    searchCalls.add(extensionId);
    return _page(query);
  }

  @override
  Future<rust.ContentDetails> fetchDetails({
    required String extensionId,
    required String contentId,
  }) async => rust.ContentDetails(
    id: contentId,
    title: contentId,
    genres: const [],
    episodes: const [],
  );

  @override
  Future<List<rust.MediaSource>> fetchSources({
    required String extensionId,
    required String contentId,
    required String episodeId,
  }) async => [];

  @override
  Future<rust.ResolvedMedia> resolveMedia(rust.MediaSource source) async =>
      throw UnimplementedError();
}

rust.ExtensionInfo _extension(
  String id,
  List<rust.CapabilityKind> capabilities, {
  List<rust.ContentKind> kinds = const [rust.ContentKind.anime],
}) => rust.ExtensionInfo(
  id: id,
  name: id,
  version: '1.0.0',
  contentKinds: kinds,
  capabilities: capabilities,
  allowedOrigins: const [],
);

rust.ContentPage _page(String title) => rust.ContentPage(
  items: [rust.ContentSummary(id: title, title: title)],
  hasNext: false,
);
