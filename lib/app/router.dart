import 'package:kyounime/shared/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:kyounime/features/bookmarks/bookmark_page.dart';
import 'package:kyounime/features/extensions/catalog/extension_catalog_page.dart';
import 'package:kyounime/features/extensions/manager/extension_page.dart';
import 'package:kyounime/features/home/home_page.dart';
import 'package:kyounime/features/extensions/source/content_source_page.dart';
import 'package:kyounime/features/extensions/details/content_details_page.dart';
import 'package:kyounime/features/player/player_page.dart';
import 'package:kyounime/features/extensions/editor/extension_editor_page.dart';
import 'package:kyounime/features/settings/settings_page.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();
final _homeNavigatorKey = GlobalKey<NavigatorState>();
final _extensionNavigatorKey = GlobalKey<NavigatorState>();
final _bookmarkNavigatorKey = GlobalKey<NavigatorState>();
final _settingsNavigatorKey = GlobalKey<NavigatorState>();

final appRouter = GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: '/home',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        return _AppNavigationShell(navigationShell: navigationShell);
      },
      branches: [
        StatefulShellBranch(
          navigatorKey: _homeNavigatorKey,
          routes: [
            GoRoute(
              path: '/home',
              name: 'home',
              pageBuilder: (context, state) =>
                  const NoTransitionPage(child: HomePage()),
            ),
          ],
        ),
        StatefulShellBranch(
          navigatorKey: _extensionNavigatorKey,
          routes: [
            GoRoute(
              path: '/extensions',
              name: 'extensions',
              pageBuilder: (context, state) =>
                  const NoTransitionPage(child: ExtensionPage()),
            ),
          ],
        ),
        StatefulShellBranch(
          navigatorKey: _bookmarkNavigatorKey,
          routes: [
            GoRoute(
              path: '/bookmarks',
              name: 'bookmarks',
              pageBuilder: (context, state) =>
                  const NoTransitionPage(child: BookmarkPage()),
            ),
          ],
        ),
        StatefulShellBranch(
          navigatorKey: _settingsNavigatorKey,
          routes: [
            GoRoute(
              path: '/settings',
              name: 'settings',
              pageBuilder: (context, state) =>
                  const NoTransitionPage(child: SettingsPage()),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: '/player',
      name: 'player',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) {
        final arguments = state.extra;
        if (arguments is! PlayerRouteArguments) {
          return Scaffold(
            appBar: AppBar(title: const Text('Player')),
            body: const Center(
              child: Text(
                'Playback session is unavailable. Open an episode again.',
              ),
            ),
          );
        }
        return PlayerPage(arguments: arguments);
      },
    ),
    GoRoute(
      path: '/extensions/catalog',
      name: 'extension-catalog',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const ExtensionCatalogPage(),
    ),
    GoRoute(
      path: '/extensions/:extensionId/editor',
      name: 'extension-editor',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => ExtensionEditorPage(
        extensionId: state.pathParameters['extensionId']!,
      ),
    ),
    GoRoute(
      path: '/source/:extensionId',
      name: 'content-source',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => ContentSourcePage(
        extensionId: state.pathParameters['extensionId']!,
        contentKind: state.uri.queryParameters['kind'] == 'manga'
            ? rust.ContentKind.manga
            : rust.ContentKind.anime,
      ),
    ),
    GoRoute(
      path: '/source/:extensionId/content/:contentId',
      name: 'content-details',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => ContentDetailsPage(
        extensionId: state.pathParameters['extensionId']!,
        contentId: state.pathParameters['contentId']!,
        contentKind: state.uri.queryParameters['kind'] == 'manga'
            ? rust.ContentKind.manga
            : rust.ContentKind.anime,
      ),
    ),
  ],
);

class _AppNavigationShell extends StatelessWidget {
  const _AppNavigationShell({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (index) {
          navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          );
        },
        destinations: [
          NavigationDestination(
            icon: Icon(LucideIcons.home),
            label: 'Home',
            selectedIcon: Icon(LucideIcons.home, color: AppColors.subtext0),
          ),
          NavigationDestination(
            icon: Icon(LucideIcons.blocks),
            label: 'Extensions',
            selectedIcon: Icon(LucideIcons.blocks, color: AppColors.subtext0),
          ),
          NavigationDestination(
            icon: Icon(LucideIcons.bookmark),
            label: 'Bookmarks',
            selectedIcon: Icon(LucideIcons.bookmark, color: AppColors.subtext0),
          ),
          NavigationDestination(
            icon: Icon(LucideIcons.settings),
            selectedIcon: Icon(LucideIcons.settings, color: AppColors.subtext0),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
