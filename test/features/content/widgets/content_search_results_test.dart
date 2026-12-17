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
      final pending = gateway.enqueue();
      controller.updateQuery('frieren');
      final request = controller.submit();

      await tester.pumpWidget(_app(controller, tappedEntries));
      await tester.pump();

      expect(find.byType(CompactCardSkeleton), findsWidgets);

      pending.complete(const rust.ContentPage(items: [], hasNext: false));
      await request;
      await tester.pumpAndSettle();
    });

    testWidgets('shows an empty state when no items are returned', (
      tester,
    ) async {
      gateway.enqueue().complete(
        const rust.ContentPage(items: [], hasNext: false),
      );
      controller.updateQuery('unknown title');
      await controller.submit();

      await tester.pumpWidget(_app(controller, tappedEntries));

      expect(find.text('No results found'), findsOneWidget);
    });

    testWidgets('shows an error state and retry action on failure', (
      tester,
    ) async {
      gateway.failure = StateError('network unavailable');
      controller.updateQuery('frieren');
      await controller.submit();

      await tester.pumpWidget(_app(controller, tappedEntries));

      expect(find.text('Search failed'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('renders results and forwards the selected entry', (
      tester,
    ) async {
      gateway.enqueue().complete(
        rust.ContentPage(
          items: [
            const rust.ContentSummary(
              id: 'frieren',
              title: 'Frieren: Beyond Journey’s End',
            ),
          ],
          hasNext: false,
        ),
      );
      controller.updateQuery('frieren');
      await controller.submit();

      await tester.pumpWidget(_app(controller, tappedEntries));

      expect(find.text('Frieren: Beyond Journey’s End'), findsOneWidget);
      await tester.tap(find.text('Frieren: Beyond Journey’s End'));
      expect(tappedEntries, hasLength(1));
      expect(tappedEntries.single.content.id, 'frieren');
      expect(tappedEntries.single.extension.id, 'alpha');
    });

    testWidgets('loads and appends the next page', (tester) async {
      gateway.enqueue().complete(
        const rust.ContentPage(
          items: [rust.ContentSummary(id: 'first', title: 'First result')],
          hasNext: true,
        ),
      );
      controller.updateQuery('frieren');
      await controller.submit();

      final nextPage = gateway.enqueue();
      await tester.pumpWidget(_app(controller, tappedEntries));
      expect(find.text('Load more'), findsOneWidget);

      await tester.tap(find.text('Load more'));
      await tester.pump();
      nextPage.complete(
        const rust.ContentPage(
          items: [rust.ContentSummary(id: 'second', title: 'Second result')],
          hasNext: false,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('First result'), findsOneWidget);
      expect(find.text('Second result'), findsOneWidget);
      expect(find.text('Load more'), findsNothing);
    });

    testWidgets('keeps current results and offers retry after next-page failure', (
      tester,
    ) async {
      gateway.enqueue().complete(
        const rust.ContentPage(
          items: [rust.ContentSummary(id: 'first', title: 'First result')],
          hasNext: true,
        ),
      );
      controller.updateQuery('frieren');
      await controller.submit();

      await tester.pumpWidget(_app(controller, tappedEntries));
      gateway.failure = StateError('network unavailable');
      await tester.tap(find.text('Load more'));
      await tester.pumpAndSettle();

      expect(find.text('First result'), findsOneWidget);
      expect(find.textContaining('Could not load the next page.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('hides the search section when no request is active', (
      tester,
    ) async {
      await tester.pumpWidget(_app(controller, tappedEntries));

      expect(find.text('Search results'), findsNothing);
      expect(find.text('No results found'), findsNothing);
    });
  });

  test('stale responses cannot replace results after source changes', () async {
    final gateway = _SearchGateway();
    final controller = ContentSearchController(
      gateway,
      contentKind: rust.ContentKind.anime,
    );
    await controller.initialize([_source(), _source(id: 'beta')]);

    final first = gateway.enqueue();
    controller.updateQuery('first source');
    final firstRequest = controller.submit();

    await controller.selectSource('beta');
    final second = gateway.enqueue();
    controller.updateQuery('second source');
    final secondRequest = controller.submit();

    second.complete(
      const rust.ContentPage(
        items: [rust.ContentSummary(id: 'beta-result', title: 'Beta result')],
        hasNext: false,
      ),
    );
    await secondRequest;

    first.complete(
      const rust.ContentPage(
        items: [rust.ContentSummary(id: 'alpha-result', title: 'Alpha result')],
        hasNext: false,
      ),
    );
    await firstRequest;

    expect(controller.results.value.single.extension.id, 'beta');
    expect(controller.results.value.single.content.id, 'beta-result');
    controller.dispose();
  });

  test('stale responses cannot replace a newer query result', () async {
    final gateway = _SearchGateway();
    final controller = ContentSearchController(
      gateway,
      contentKind: rust.ContentKind.anime,
    );
    await controller.initialize([_source()]);

    final first = gateway.enqueue();
    controller.updateQuery('first');
    final firstRequest = controller.submit();

    final second = gateway.enqueue();
    controller.updateQuery('second');
    final secondRequest = controller.submit();

    second.complete(
      const rust.ContentPage(
        items: [rust.ContentSummary(id: 'new', title: 'New result')],
        hasNext: false,
      ),
    );
    await secondRequest;

    first.complete(
      const rust.ContentPage(
        items: [rust.ContentSummary(id: 'old', title: 'Old result')],
        hasNext: false,
      ),
    );
    await firstRequest;

    expect(controller.results.value.map((entry) => entry.content.id), ['new']);
    expect(controller.isLoading.value, isFalse);
    controller.dispose();
  });
}

Widget _app(
  ContentSearchController controller,
  List<SectionEntry> tappedEntries,
) => MaterialApp(
  home: Scaffold(
    body: SingleChildScrollView(
      child: ContentSearchResults(
        controller: controller,
        onResultTap: (_, entry) => tappedEntries.add(entry),
      ),
    ),
  ),
);

rust.ExtensionInfo _source({String id = 'alpha'}) => rust.ExtensionInfo(
  id: id,
  name: id,
  version: '1.0.0',
  contentKinds: [rust.ContentKind.anime],
  capabilities: [rust.CapabilityKind.search],
  allowedOrigins: [],
);

final class _SearchGateway implements ContentGateway {
  final List<Completer<rust.ContentPage>> _pending = [];
  Object? failure;

  Completer<rust.ContentPage> enqueue() {
    final completer = Completer<rust.ContentPage>();
    _pending.add(completer);
    return completer;
  }

  @override
  Future<rust.ContentPage> search({
    required String extensionId,
    required String query,
    required int page,
  }) async {
    if (failure != null) throw failure!;
    return _pending.removeAt(0).future;
  }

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
