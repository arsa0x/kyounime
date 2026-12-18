import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/core/extensions/content_failure.dart';
import 'package:kyounime/features/content/data/content_gateway.dart';
import 'package:kyounime/features/sources/browse/content_source_controller.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;

void main() {
  group('ContentSourceController', () {
    late _FakeGateway gateway;
    late ContentSourceController controller;

    setUp(() {
      gateway = _FakeGateway();
      controller = ContentSourceController(
        extensionId: 'alpha',
        gateway: gateway,
        contentKind: rust.ContentKind.anime,
      );
    });

    test('loads manga content through the same source controller', () async {
      gateway.installed = [
        _extension(contentKinds: const [rust.ContentKind.manga]),
      ];
      controller.dispose();
      controller = ContentSourceController(
        extensionId: 'alpha',
        gateway: gateway,
        contentKind: rust.ContentKind.manga,
      );

      await controller.initialize();

      expect(controller.extension.value?.id, 'alpha');
      expect(gateway.requestedContentKinds, [rust.ContentKind.manga]);
      expect(controller.items.value.map((item) => item.id), ['ongoing-1']);
    });

    test('loads the first supported listing capability', () async {
      await controller.initialize();

      expect(controller.extension.value?.id, 'alpha');
      expect(gateway.requestedContentKinds, [rust.ContentKind.anime]);
      expect(controller.selectedCapability.value, rust.CapabilityKind.ongoing);
      expect(controller.items.value.map((item) => item.id), ['ongoing-1']);
      expect(gateway.ongoingPages, [1]);
    });

    test('switches to trending and resets pagination', () async {
      await controller.initialize();
      await controller.loadMore();
      await controller.selectCapability(rust.CapabilityKind.trending);

      expect(controller.selectedCapability.value, rust.CapabilityKind.trending);
      expect(gateway.trendingPages, [1]);
      expect(controller.page.value, 1);
      expect(controller.items.value.map((item) => item.id), ['trending-1']);
    });

    test('searches with trimmed query and paginates', () async {
      await controller.initialize();
      await controller.search('  frieren  ');

      expect(controller.selectedCapability.value, rust.CapabilityKind.search);
      expect(gateway.searchQueries, ['frieren']);
      expect(gateway.searchPages, [1]);

      await controller.loadMore();

      expect(gateway.searchPages, [1, 2]);
      expect(controller.items.value.map((item) => item.id), [
        'search-1',
        'search-2',
      ]);
    });

    test('does not search when extension lacks search capability', () async {
      gateway.installed = [
        _extension(capabilities: const [rust.CapabilityKind.ongoing]),
      ];

      await controller.initialize();
      await controller.search('test');

      expect(gateway.searchQueries, isEmpty);
      expect(controller.selectedCapability.value, rust.CapabilityKind.ongoing);
    });

    test('reports missing extension', () async {
      gateway.installed = [];

      await controller.initialize();

      expect(controller.error.value, isA<ContentFailure>());
      expect(
        (controller.error.value! as ContentFailure).category,
        ContentFailureCategory.extension,
      );
    });

    test('captures listing errors and clears loading state', () async {
      gateway.ongoingError = StateError('Source failed');

      await controller.initialize();

      expect(controller.error.value, isA<ContentFailure>());
      expect(controller.isLoading.value, isFalse);
    });
  });
}

rust.ExtensionInfo _extension({
  List<rust.ContentKind> contentKinds = const [rust.ContentKind.anime],
  List<rust.CapabilityKind> capabilities = const [
    rust.CapabilityKind.ongoing,
    rust.CapabilityKind.trending,
    rust.CapabilityKind.search,
  ],
}) => rust.ExtensionInfo(
  id: 'alpha',
  name: 'Alpha',
  version: '1.0.0',
  contentKinds: contentKinds,
  capabilities: capabilities,
  allowedOrigins: const [],
);

rust.ContentSummary _summary(String id) =>
    rust.ContentSummary(id: id, title: id);

rust.ContentPage _page(String id, {bool hasNext = false}) =>
    rust.ContentPage(items: [_summary(id)], hasNext: hasNext);

final class _FakeGateway implements ContentGateway {
  List<rust.ExtensionInfo> installed = [_extension()];
  final List<int> ongoingPages = [];
  final List<rust.ContentKind> requestedContentKinds = [];
  final List<int> trendingPages = [];
  final List<int> searchPages = [];
  final List<String> searchQueries = [];
  Object? ongoingError;

  @override
  Future<List<rust.ExtensionInfo>> listExtensions() async => installed;

  @override
  Future<rust.ContentPage> fetchSection({
    required String extensionId,
    required rust.ContentKind contentKind,
    required rust.CapabilityKind capability,
    int page = 1,
  }) async {
    requestedContentKinds.add(contentKind);
    switch (capability) {
      case rust.CapabilityKind.ongoing:
        ongoingPages.add(page);

        if (ongoingError != null) {
          throw ongoingError!;
        }

        return _page('ongoing-$page', hasNext: page == 1);

      case rust.CapabilityKind.trending:
        trendingPages.add(page);
        return _page('trending-$page', hasNext: page == 1);

      default:
        return const rust.ContentPage(items: [], hasNext: false);
    }
  }

  @override
  Future<rust.ContentPage> search({
    required String extensionId,
    required String query,
    required int page,
  }) async {
    searchQueries.add(query);
    searchPages.add(page);
    return _page('search-$page', hasNext: page == 1);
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
}
