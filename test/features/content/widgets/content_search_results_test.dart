import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/features/content/controllers/content_search_controller.dart';
import 'package:kyounime/features/content/data/content_gateway.dart';
import 'package:kyounime/features/content/models/section_entry.dart';
import 'package:kyounime/features/content/widgets/content_search_results.dart';
import 'package:kyounime/shared/widgets/compact_card.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:material_ui/material_ui.dart';

void main() {
  group('ContentSearchResults', () {
    late _SearchGateway gateway;
    late ContentSearchController controller;
    late List<SectionEntry> tappedEntries;

    setUp(() async {
      gateway = _SearchGateway();
      controller = ContentSearchController(
        gateway,
        contentKind: rust.ContentKind.anime,
      );
      tappedEntries = [];
      await controller.initialize([_source()]);
    });

    tearDown(() {
      controller.dispose();
    });

    testWidgets('shows loading while a request is pending', (tester) async {
      gateway.nextResult = Completer<rust.ContentPage>();
      controller.updateQuery('frieren');
      final request = controller.submit();

      await tester.pumpWidget(_app());
      await tester.pump();

      expect(find.byType(CompactCardSkeleton), findsWidgets);

      gateway.nextResult!.complete(
        const rust.ContentPage(items: [], hasNext: false),
      );
      await request;
      await tester.pumpAndSettle();
    });

    testWidgets('shows an empty state when no items are returned', (
      tester,
    ) async {
      gateway.nextResult = Completer<rust.ContentPage>()
        ..complete(const rust.ContentPage(items: [], hasNext: false));
      controller.updateQuery('unknown title');
      await controller.submit();

      await tester.pumpWidget(_app());

      expect(find.text('No results found'), findsOneWidget);
    });

    testWidgets('shows an error state and retry action on failure', (
      tester,
    ) async {
      gateway.nextResult = Completer<rust.ContentPage>()
        ..completeError(StateError('network unavailable'));
      controller.updateQuery('frieren');
      await controller.submit();

      await tester.pumpWidget(_app());

      expect(find.text('Search failed'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('renders results and forwards the selected entry', (
      tester,
    ) async {
      gateway.nextResult = Completer<rust.ContentPage>()
        ..complete(
          rust.ContentPage(
            items: [
              rust.ContentSummary(
                id: 'frieren',
                title: 'Frieren: Beyond Journey’s End',
              ),
            ],
            hasNext: false,
          ),
        );
      controller.updateQuery('frieren');
      await controller.submit();

      await tester.pumpWidget(_app());

      expect(find.text('Frieren: Beyond Journey’s End'), findsOneWidget);
      await tester.tap(find.text('Frieren: Beyond Journey’s End'));
      expect(tappedEntries, hasLength(1));
      expect(tappedEntries.single.content.id, 'frieren');
      expect(tappedEntries.single.extension.id, 'alpha');
    });

    testWidgets('hides the search section when no request is active', (
      tester,
    ) async {
      await tester.pumpWidget(_app());

      expect(find.text('Search results'), findsNothing);
      expect(find.text('No results found'), findsNothing);
    });
  });
}

Widget _app() => MaterialApp(
  home: Builder(
    builder: (context) => Scaffold(
      body: SingleChildScrollView(
        child: ContentSearchResults(
          controller: _activeController!,
          onResultTap: (_, entry) => _activeTapped!.add(entry),
        ),
      ),
    ),
  ),
);

ContentSearchController? _activeController;
List<SectionEntry>? _activeTapped;

rust.ExtensionInfo _source() => const rust.ExtensionInfo(
  id: 'alpha',
  name: 'Alpha',
  version: '1.0.0',
  contentKinds: [rust.ContentKind.anime],
  capabilities: [rust.CapabilityKind.search],
  allowedOrigins: [],
);

final class _SearchGateway implements ContentGateway {
  Completer<rust.ContentPage>? nextResult;

  @override
  Future<rust.ContentPage> search({
    required String extensionId,
    required String query,
    required int page,
  }) => nextResult!.future;

  @override
  Future<List<rust.ExtensionInfo>> listExtensions() async => [];

  @override
  Future<rust.ContentPage> fetchSection({
    required String extensionId,
    required rust.ContentKind contentKind,
    required rust.CapabilityKind capability,
    int page = 1,
  }) async => const rust.ContentPage(items: [], hasNext: false);

  @override
  Future<rust.ContentDetails> fetchDetails({
    required String extensionId,
    required String contentId,
  }) => throw UnimplementedError();
}
