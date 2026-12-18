import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kyounime/features/more/more_page.dart';
import 'package:kyounime/features/more/settings_page.dart';
import 'package:kyounime/features/more/storage_page.dart';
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
          builder: (context, state) => const StoragePage(),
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
    await tester.ensureVisible(storageEntry);
    await tester.tap(storageEntry);
    // The storage page starts an asynchronous filesystem scan; don't wait
    // for its loading indicator to disappear in this navigation test.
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
