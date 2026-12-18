import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/core/extensions/content_failure.dart';
import 'package:kyounime/features/content/controllers/content_details_controller.dart';
import 'package:kyounime/features/content/data/content_gateway.dart';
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

    tearDown(() => controller.dispose());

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
      expect(controller.error.value, isA<ContentFailure>());
      expect(
        (controller.error.value! as ContentFailure).category,
        ContentFailureCategory.extension,
      );
      expect(gateway.detailsRequests, 0);
    });

    test('reports an extension that is not installed', () async {
      gateway.installed = [];

      await controller.initialize();

      expect(controller.details.value, isNull);
      expect(controller.error.value, isA<ContentFailure>());
    });

    test('ignores an older details request that completes last', () async {
      final older = Completer<rust.ContentDetails>();
      final newer = Completer<rust.ContentDetails>();
      gateway.pendingDetails.addAll([older, newer]);

      final olderRequest = controller.initialize();
      // Let the first request pass listExtensions() and enter fetchDetails().
      await Future<void>.delayed(Duration.zero);
      final newerRequest = controller.initialize();

      await Future<void>.delayed(Duration.zero);
      newer.complete(_details('New result'));
      await newerRequest;
      older.complete(_details('Old result'));
      await olderRequest;

      expect(controller.details.value?.title, 'New result');
      expect(controller.isLoading.value, isFalse);
      expect(controller.error.value, isNull);
    });

    test('does not update signals after disposal during a request', () async {
      final pending = Completer<rust.ContentDetails>();
      gateway.pendingDetails.add(pending);

      final request = controller.initialize();
      await Future<void>.delayed(Duration.zero);
      controller.dispose();

      pending.complete(_details('Late result'));
      await request;
    });
  });
}

rust.ContentDetails _details(String title) => rust.ContentDetails(
  id: 'frieren',
  title: title,
  description: 'An elf mage.',
  status: 'Completed',
  genres: const ['Adventure', 'Fantasy'],
  episodes: const [rust.Episode(id: 'ep-1', title: 'Episode 1', number: 1)],
);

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
  final List<Completer<rust.ContentDetails>> pendingDetails = [];
  final List<String> sourceRequests = [];

  @override
  Future<List<rust.ExtensionInfo>> listExtensions() async => installed;

  @override
  Future<rust.ContentDetails> fetchDetails({
    required String extensionId,
    required String contentId,
  }) async {
    detailsRequests++;
    if (pendingDetails.isNotEmpty) return pendingDetails.removeAt(0).future;
    return _details('Frieren');
  }

  @override
  Future<rust.ContentPage> fetchSection({
    required String extensionId,
    required rust.ContentKind contentKind,
    required rust.CapabilityKind capability,
    int page = 1,
  }) async => const rust.ContentPage(items: [], hasNext: false);

  @override
  Future<rust.ContentPage> search({
    required String extensionId,
    required String query,
    required int page,
  }) async => const rust.ContentPage(items: [], hasNext: false);
}
