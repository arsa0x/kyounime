import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kyounime/features/more/more_page.dart';
import 'package:kyounime/features/more/settings_page.dart';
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
          path: '/settings',
          name: 'settings',
          builder: (context, state) => const SettingsPage(),
        ),
        GoRoute(
          path: '/bookmarks',
          name: 'bookmarks',
          builder: (context, state) => const Scaffold(
            body: Text('Bookmarks destination'),
          ),
        ),
        GoRoute(
          path: '/extensions',
          name: 'extensions',
          builder: (context, state) => const Scaffold(
            body: Text('Extensions destination'),
          ),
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

  testWidgets('More page shows only implemented destinations', (tester) async {
    await pumpMorePage(tester);

    expect(find.text('Your library'), findsOneWidget);
    expect(find.text('Application'), findsOneWidget);
    expect(find.text('Bookmarks'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Extensions'), findsOneWidget);
    expect(find.text('Help & support'), findsNothing);
    expect(find.text('Community'), findsNothing);
    expect(find.text('Preferences'), findsNothing);
  });

  testWidgets('Settings entry opens the settings page', (tester) async {
    await pumpMorePage(tester);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    expect(find.byType(SettingsPage), findsOneWidget);
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);
  });

  testWidgets('Extensions entry opens extension management', (tester) async {
    await pumpMorePage(tester);

    await tester.tap(find.text('Extensions'));
    await tester.pumpAndSettle();

    expect(find.text('Extensions destination'), findsOneWidget);
  });
}
