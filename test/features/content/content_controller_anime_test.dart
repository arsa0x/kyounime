import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/core/extensions/content_failure.dart';

import 'package:kyounime/features/content/controllers/content_controller.dart';
import 'package:kyounime/features/content/data/content_gateway.dart';
import 'package:kyounime/features/content/data/source_selection_store.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;

void main() {
  group('AnimeController', () {
    late _FakeGateway gateway;
    late ContentController controller;
    late _FakeSelectionStore selectionStore;

    setUp(() {
      gateway = _FakeGateway();
      selectionStore = _FakeSelectionStore();
      controller = ContentController(
        contentKind: rust.ContentKind.anime,
        gateway: gateway,
        selectionStore: selectionStore,
      );
    });

    test('loads trending entries from the first source by default', () async {
      await controller.initialize();

      expect(controller.trending.items.value, hasLength(1));

      expect(
        controller.trending.items.value.map((entry) => entry.extension.id),
        ['alpha'],
      );

      expect(
        gateway.sectionCalls
            .where((call) => call.capability == rust.CapabilityKind.trending)
            .map((call) => call.extensionId),
        ['alpha'],
      );
    });

    test(
      'ongoing filter only queries sources with ongoing capability',
      () async {
        await controller.initialize();

        final calls = gateway.sectionCalls.where(
          (call) => call.capability == rust.CapabilityKind.ongoing,
        );

        expect(calls.map((call) => call.extensionId), ['alpha']);

        expect(controller.ongoing.items.value.single.extension.id, 'alpha');
      },
    );

    test('source selection limits the listing to that source', () async {
      await controller.initialize();

      expect(controller.trending.selectedSourceId.value, 'alpha');

      await controller.trending.selectSource('beta');

      final calls = gateway.sectionCalls.where(
        (call) => call.capability == rust.CapabilityKind.trending,
      );

      expect(calls.map((call) => call.extensionId), ['alpha', 'beta']);
      expect(controller.trending.items.value.single.extension.id, 'beta');
    });

    test('selecting all sources loads every supported source', () async {
      await controller.initialize();

      await controller.trending.selectSource(null);

      expect(controller.trending.selectedSourceId.value, isNull);
      expect(
        controller.trending.items.value.map((entry) => entry.extension.id),
        ['alpha', 'beta'],
      );
    });

    test('retains failures when some selected sources fail', () async {
      gateway.failingSourceId = 'beta';
      await controller.initialize();

      await controller.trending.selectSource(null);

      expect(
        controller.trending.items.value.map((entry) => entry.extension.id),
        ['alpha'],
      );
      expect(controller.trending.sourceFailures.value, hasLength(1));
      expect(controller.trending.sourceFailures.value.single.sourceId, 'beta');
      expect(
        controller.trending.sourceFailures.value.single.category,
        ContentFailureCategory.application,
      );
    });

    test('refresh preserves the active source selection', () async {
      await controller.initialize();
      await controller.trending.selectSource('beta');

      await controller.trending.refresh();

      expect(controller.trending.selectedSourceId.value, 'beta');
      expect(
        selectionStore.values['content.source_selection.v1.anime.trending'],
        'beta',
      );
      expect(
        controller.trending.items.value.map((entry) => entry.extension.id),
        ['beta'],
      );
      expect(
        gateway.sectionCalls
            .where((call) => call.capability == rust.CapabilityKind.trending)
            .map((call) => call.extensionId),
        ['alpha', 'beta', 'beta'],
      );
    });

    test(
      'reinitializing preserves an explicit all-sources selection',
      () async {
        await controller.initialize();
        await controller.trending.selectSource(null);

        await controller.initialize();

        expect(controller.trending.selectedSourceId.value, isNull);
        expect(
          controller.trending.items.value.map((entry) => entry.extension.id),
          ['alpha', 'beta'],
        );
      },
    );

    test('refresh preserves the all-sources selection', () async {
      await controller.initialize();
      await controller.trending.selectSource(null);

      await controller.trending.refresh();

      expect(controller.trending.selectedSourceId.value, isNull);
      expect(
        controller.trending.items.value.map((entry) => entry.extension.id),
        ['alpha', 'beta'],
      );
    });

    //     test('search only calls sources that declare search capability', () async {
    //       await controller.initialize();
    //       await controller.search('  frieren  ');
    //
    //       expect(gateway.searchCalls, ['alpha']);
    //       expect(controller.searchQuery.value, 'frieren');
    //       expect(controller.items.value.single.content.title, 'frieren');
    //     });

    test('restores a source selection from preferences', () async {
      selectionStore.values['content.source_selection.v1.anime.trending'] =
          'beta';

      await controller.initialize();

      expect(controller.trending.selectedSourceId.value, 'beta');
      expect(controller.trending.items.value.single.extension.id, 'beta');
    });

    test(
      'preserves an unavailable source preference for later recovery',
      () async {
        selectionStore.values['content.source_selection.v1.anime.trending'] =
            'missing';

        await controller.initialize();

        expect(controller.trending.selectedSourceId.value, 'alpha');
        expect(
          selectionStore.values['content.source_selection.v1.anime.trending'],
          'missing',
        );

        gateway.installed.add(
          _extension('missing', [rust.CapabilityKind.trending]),
        );
        await controller.initialize();

        expect(controller.trending.selectedSourceId.value, 'missing');
        expect(controller.trending.items.value.single.extension.id, 'missing');
      },
    );

    test('stores preferences independently for each section', () async {
      await controller.initialize();
      await controller.ongoing.selectSource('alpha');

      expect(
        selectionStore.values['content.source_selection.v1.anime.ongoing'],
        'alpha',
      );
      expect(
        selectionStore.values.containsKey(
          'content.source_selection.v1.anime.trending',
        ),
        isFalse,
      );
    });

    test('does not change selection when preference storage fails', () async {
      await controller.initialize();
      selectionStore.failWrites = true;

      await expectLater(
        controller.trending.selectSource('beta'),
        throwsA(isA<StateError>()),
      );

      expect(controller.trending.selectedSourceId.value, 'alpha');
      expect(controller.trending.items.value.single.extension.id, 'alpha');
    });

    test('persists all-sources as an explicit preference', () async {
      await controller.initialize();
      await controller.trending.selectSource(null);

      expect(
        selectionStore.values['content.source_selection.v1.anime.trending'],
        '__all_sources__',
      );
    });

    test('filters out extensions that do not provide anime', () async {
      await controller.initialize();

      expect(
        gateway.sectionCalls.every(
          (call) => call.contentKind == rust.ContentKind.anime,
        ),
        isTrue,
      );

      expect(
        controller.ongoing.items.value.any(
          (entry) => entry.extension.id == 'anime',
        ),
        isFalse,
      );
    });
  });
}

final class _FakeGateway implements ContentGateway {
  final sectionCalls = <_SectionCall>[];
  final searchCalls = <String>[];
  String? failingSourceId;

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
  Future<rust.ContentPage> fetchSection({
    required String extensionId,
    required rust.ContentKind contentKind,
    required rust.CapabilityKind capability,
    int page = 1,
  }) async {
    sectionCalls.add(
      _SectionCall(
        extensionId: extensionId,
        contentKind: contentKind,
        capability: capability,
        page: page,
      ),
    );

    if (extensionId == failingSourceId) {
      throw StateError('Simulated source failure');
    }

    return _page('$extensionId-${capability.name}');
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
}

final class _SectionCall {
  const _SectionCall({
    required this.extensionId,
    required this.contentKind,
    required this.capability,
    required this.page,
  });

  final String extensionId;
  final rust.ContentKind contentKind;
  final rust.CapabilityKind capability;
  final int page;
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

final class _FakeSelectionStore implements SourceSelectionStore {
  final values = <String, String>{};
  bool failWrites = false;

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    if (failWrites) throw StateError('Preference storage failed');
    values[key] = value;
  }
}
