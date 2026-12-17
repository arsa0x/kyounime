import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/features/content/controllers/section_controller.dart';
import 'package:kyounime/features/content/data/content_gateway.dart';
import 'package:kyounime/features/content/data/source_selection_store.dart';
import 'package:kyounime/features/content/widgets/featured_carousel.dart';
import 'package:kyounime/shared/widgets/compact_card.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'shows featured-card skeletons while carousel content is loading',
    (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final gateway = _PendingSectionGateway();
      final controller = SectionController(
        gateway,
        type: SectionType.trending,
        contentKind: rust.ContentKind.anime,
        selectionStore: _MemorySelectionStore(),
      );
      addTearDown(controller.dispose);

      final initialization = controller.initialize([_source()]);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CarouselSection(controller: controller),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(FeaturedCardSkeleton), findsNWidgets(4));
      expect(find.byType(CompactCardSkeleton), findsNothing);
      expect(tester.takeException(), isNull);

      gateway.pending.complete(
        const rust.ContentPage(items: [], hasNext: false),
      );
      await initialization;
      await tester.pumpAndSettle();
    },
  );

  testWidgets('featured skeleton uses the featured card height', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            height: 260,
            child: FeaturedCardSkeleton(),
          ),
        ),
      ),
    );

    expect(tester.getSize(find.byType(FeaturedCardSkeleton)).height, 260);
    expect(tester.takeException(), isNull);
  });
}

rust.ExtensionInfo _source() => const rust.ExtensionInfo(
  id: 'alpha',
  name: 'Alpha',
  version: '1.0.0',
  contentKinds: [rust.ContentKind.anime],
  capabilities: [rust.CapabilityKind.trending],
  allowedOrigins: [],
);

final class _MemorySelectionStore implements SourceSelectionStore {
  @override
  Future<String?> read(String key) async => null;

  @override
  Future<void> write(String key, String value) async {}
}

final class _PendingSectionGateway implements ContentGateway {
  final Completer<rust.ContentPage> pending = Completer<rust.ContentPage>();

  @override
  Future<rust.ContentPage> fetchSection({
    required String extensionId,
    required rust.ContentKind contentKind,
    required rust.CapabilityKind capability,
    int page = 1,
  }) => pending.future;

  @override
  Future<List<rust.ExtensionInfo>> listExtensions() async => [_source()];

  @override
  Future<rust.ContentPage> search({
    required String extensionId,
    required String query,
    required int page,
  }) => throw UnimplementedError();

  @override
  Future<rust.ContentDetails> fetchDetails({
    required String extensionId,
    required String contentId,
  }) => throw UnimplementedError();
}
