import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/features/content/controllers/content_search_controller.dart';
import 'package:kyounime/features/content/data/content_gateway.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;

void main() {
  group('ContentSearchController', () {
    late _FakeGateway gateway;
    late ContentSearchController controller;

    setUp(() {
      gateway = _FakeGateway();
      controller = ContentSearchController(
        gateway,
        contentKind: rust.ContentKind.anime,
      );
    });

    tearDown(() {
      controller.dispose();
    });

    test('ignores empty and whitespace-only queries', () async {
      await controller.initialize([_source('alpha')]);

      controller.updateQuery('   ');
      await controller.submit();

      expect(gateway.searchCalls, isEmpty);
      expect(controller.isSearchActive.value, isFalse);
    });

    test('searches the selected source with a trimmed query', () async {
      await controller.initialize([_source('alpha'), _source('beta')]);

      await controller.selectSource('beta');
      controller.updateQuery('  frieren  ');
      await controller.submit();

      expect(gateway.searchCalls, [
        (extensionId: 'beta', query: 'frieren', page: 1),
      ]);
      expect(controller.isSearchActive.value, isTrue);
    });

    test('changing source resets the active search state', () async {
      await controller.initialize([_source('alpha'), _source('beta')]);
      controller.updateQuery('frieren');
      await controller.submit();

      await controller.selectSource('beta');

      expect(controller.selectedSourceId.value, 'beta');
      expect(controller.query.value, isEmpty);
      expect(controller.selectedGenreId.value, isNull);
      expect(controller.results.value, isEmpty);
      expect(controller.isSearchActive.value, isFalse);
    });

    test(
      'genre search is available only when both capabilities exist',
      () async {
        await controller.initialize([
          _source(
            'alpha',
            capabilities: [
              rust.CapabilityKind.search,
              rust.CapabilityKind.genres,
            ],
          ),
        ]);

        expect(controller.supportsGenreSearch, isFalse);
        expect(gateway.genreCalls, isEmpty);
      },
    );

    test(
      'loads and searches genres for a source with both capabilities',
      () async {
        await controller.initialize([
          _source(
            'alpha',
            capabilities: [
              rust.CapabilityKind.search,
              rust.CapabilityKind.genres,
              rust.CapabilityKind.genreSearch,
            ],
          ),
        ]);

        expect(controller.supportsGenreSearch, isTrue);
        expect(controller.genres.value, [
          rust.Genre(id: 'action', name: 'Action'),
        ]);

        controller.selectGenre('action');
        await controller.submit();

        expect(gateway.genreSearchCalls, [
          (
            extensionId: 'alpha',
            genreId: 'action',
            contentKind: rust.ContentKind.anime,
            page: 1,
          ),
        ]);
      },
    );

    test('supports genre-only sources without keyword search', () async {
      await controller.initialize([
        _source(
          'genre-only',
          capabilities: [
            rust.CapabilityKind.genres,
            rust.CapabilityKind.genreSearch,
          ],
        ),
      ]);

      expect(controller.selectedSourceId.value, 'genre-only');
      expect(controller.supportsTextSearch, isFalse);
      expect(controller.supportsGenreSearch, isTrue);
      expect(controller.genres.value, [
        rust.Genre(id: 'action', name: 'Action'),
      ]);

      controller.selectGenre('action');
      await controller.submit();

      expect(gateway.searchCalls, isEmpty);
      expect(gateway.genreSearchCalls.single.extensionId, 'genre-only');
    });

    test('clearing search restores the collection mode', () async {
      await controller.initialize([_source('alpha')]);
      controller.updateQuery('frieren');
      await controller.submit();

      controller.clear();

      expect(controller.query.value, isEmpty);
      expect(controller.isSearchActive.value, isFalse);
      expect(controller.results.value, isEmpty);
    });
  });
}

rust.ExtensionInfo _source(
  String id, {
  List<rust.CapabilityKind> capabilities = const [rust.CapabilityKind.search],
}) {
  return rust.ExtensionInfo(
    id: id,
    name: id,
    version: '1.0.0',
    contentKinds: const [rust.ContentKind.anime],
    capabilities: capabilities,
    allowedOrigins: const [],
  );
}

final class _FakeGateway implements ContentGateway, GenreContentGateway {
  final List<({String extensionId, String query, int page})> searchCalls = [];
  final List<String> genreCalls = [];
  final List<
    ({
      String extensionId,
      String genreId,
      rust.ContentKind contentKind,
      int page,
    })
  >
  genreSearchCalls = [];

  @override
  Future<List<rust.ExtensionInfo>> listExtensions() async => [];

  @override
  Future<rust.ContentPage> fetchSection({
    required String extensionId,
    required rust.ContentKind contentKind,
    required rust.CapabilityKind capability,
    int page = 1,
  }) async => _emptyPage();

  @override
  Future<rust.ContentPage> search({
    required String extensionId,
    required String query,
    required int page,
  }) async {
    searchCalls.add((extensionId: extensionId, query: query, page: page));
    return _emptyPage();
  }

  @override
  Future<List<rust.Genre>> fetchGenres({
    required String extensionId,
    required rust.ContentKind contentKind,
  }) async {
    genreCalls.add(extensionId);
    return [rust.Genre(id: 'action', name: 'Action')];
  }

  @override
  Future<rust.ContentPage> searchByGenre({
    required String extensionId,
    required String genreId,
    required rust.ContentKind contentKind,
    required int page,
  }) async {
    genreSearchCalls.add((
      extensionId: extensionId,
      genreId: genreId,
      contentKind: contentKind,
      page: page,
    ));
    return _emptyPage();
  }

  @override
  Future<rust.ContentDetails> fetchDetails({
    required String extensionId,
    required String contentId,
  }) {
    throw UnimplementedError();
  }

  rust.ContentPage _emptyPage() => rust.ContentPage(items: [], hasNext: false);
}
