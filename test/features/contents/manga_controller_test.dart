import 'package:flutter_test/flutter_test.dart';

import 'package:kyounime/features/extensions/shared/content_controller.dart';
import 'package:kyounime/features/extensions/shared/content_gateway.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;

void main() {
  group('MangaController', () {
    late _FakeGateway gateway;
    late ContentController controller;

    setUp(() {
      gateway = _FakeGateway();
      controller = ContentController(
        contentKind: rust.ContentKind.manga,
        gateway: gateway,
      );
    });

    test('loads trending entries from all installed manga sources', () async {
      await controller.initialize();

      expect(controller.trending.items.value, hasLength(2));

      expect(
        controller.trending.items.value.map((entry) => entry.extension.id),
        ['alpha', 'beta'],
      );

      expect(
        gateway.sectionCalls
            .where((call) => call.capability == rust.CapabilityKind.trending)
            .map((call) => call.extensionId),
        ['alpha', 'beta'],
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

      expect(calls.map((call) => call.extensionId), ['alpha', 'beta', 'beta']);
      expect(controller.trending.items.value.single.extension.id, 'beta');
    });

    //     test('search only calls sources that declare search capability', () async {
    //       await controller.initialize();
    //       await controller.search('  frieren  ');
    //
    //       expect(gateway.searchCalls, ['alpha']);
    //       expect(controller.searchQuery.value, 'frieren');
    //       expect(controller.items.value.single.content.title, 'frieren');
    //     });

    test('filters out extensions that do not provide manga', () async {
      await controller.initialize();

      expect(controller.trending.sources.value.map((source) => source.id), [
        'alpha',
        'beta',
      ]);

      expect(
        gateway.sectionCalls.every(
          (call) => call.contentKind == rust.ContentKind.manga,
        ),
        isTrue,
      );

      expect(
        controller.trending.items.value.any(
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

  final installed = [
    _extension(
      'alpha',
      [
        rust.CapabilityKind.trending,
        rust.CapabilityKind.ongoing,
        rust.CapabilityKind.search,
      ],
      kinds: const [rust.ContentKind.manga],
    ),
    _extension(
      'beta',
      [rust.CapabilityKind.trending],
      kinds: const [rust.ContentKind.manga],
    ),
    _extension(
      'anime',
      [rust.CapabilityKind.trending],
      kinds: const [rust.ContentKind.anime],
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
  List<rust.ContentKind> kinds = const [rust.ContentKind.manga],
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
