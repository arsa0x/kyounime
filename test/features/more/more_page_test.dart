import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kyounime/features/more/more_page.dart';
import 'package:kyounime/features/more/settings_page.dart';
import 'package:kyounime/features/more/storage_page.dart';
import 'package:kyounime/core/storage/storage_service.dart';
import 'package:kyounime/shared/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late GoRouter router;

  setUp(() {
    router = GoRouter(
      initialLocation: '/more',
      routes: [
        GoRoute(
          path: '/more',
          name: 'more',
          builder: (context, state) => const MorePage(),
        ),
        GoRoute(
          path: '/settings/storage',
          name: 'storage',
          builder: (context, state) => StoragePage(service: _FakeStorageService()),
        ),
        GoRoute(
          path: '/settings',
          name: 'settings',
          builder: (context, state) => const SettingsPage(),
        ),
      ],
    );
  });

  tearDown(() => router.dispose());

  Future<void> pumpMorePage(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: router,
        theme: AppTheme.dark,
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('More page shows an extension overview and app actions', (
    tester,
  ) async {
    await pumpMorePage(tester);

    expect(find.text('OVERVIEW'), findsOneWidget);
    expect(find.text('Extension runtime'), findsOneWidget);
    expect(find.text('Installed'), findsOneWidget);
    expect(find.text('Running'), findsOneWidget);
    expect(find.text('Broken'), findsOneWidget);
    expect(find.text('APPLICATION'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('About KyouNime'), findsOneWidget);

    expect(find.text('Bookmarks'), findsNothing);
    expect(find.text('Extensions'), findsNothing);
    expect(find.text('Help & support'), findsNothing);
    expect(find.text('Community'), findsNothing);
    expect(find.text('Preferences'), findsNothing);
  });

  testWidgets('uninitialized extension service shows unavailable state', (
    tester,
  ) async {
    await pumpMorePage(tester);

    expect(find.text('Unavailable'), findsOneWidget);
    expect(find.text('Extension information is unavailable until the '
        'extension service is initialized.'), findsOneWidget);
  });

  testWidgets('Settings entry opens the settings page', (tester) async {
    await pumpMorePage(tester);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    expect(find.byType(SettingsPage), findsOneWidget);
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);
    expect(find.text('Storage'), findsOneWidget);

    final storageEntry = find.text('Storage usage');
    final storageTile = find.ancestor(
      of: storageEntry,
      matching: find.byType(ListTile),
    );
    expect(storageTile, findsOneWidget);
    await tester.ensureVisible(storageTile);
    await tester.tap(storageTile);
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/settings/storage');
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(StoragePage), findsOneWidget);
  });

  testWidgets('About entry opens the application information dialog', (
    tester,
  ) async {
    await pumpMorePage(tester);

    await tester.tap(find.text('About KyouNime'));
    await tester.pumpAndSettle();

    expect(find.text('KyouNime'), findsWidgets);
    expect(find.text('A community-driven anime and manga experience.'),
        findsOneWidget);
  });
}


class _FakeStorageService extends StorageService {
  @override
  Future<StorageUsage> getUsage() async => const StorageUsage(
        databaseBytes: 0,
        extensionBytes: 0,
        temporaryBytes: 0,
        imageCacheBytes: 0,
        imageCacheEntries: 0,
      );

  @override
  Future<void> clearTemporaryCache() async {}

  @override
  void clearImageCache() {}
}
