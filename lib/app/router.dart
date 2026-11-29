import 'package:kyounime/features/explore/explore_page.dart';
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
final _exploreNavigatorKey = GlobalKey<NavigatorState>();
final _extensionNavigatorKey = GlobalKey<NavigatorState>();
final _bookmarkNavigatorKey = GlobalKey<NavigatorState>();
final _settingsNavigatorKey = GlobalKey<NavigatorState>();

final appRouter = GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: '/home',
  routes: [
    StatefulShellRoute(
      navigatorContainerBuilder: (context, navigationShell, children) {
        return _AnimatedBranchContainer(
          currentIndex: navigationShell.currentIndex,
          children: children,
        );
      },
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
          navigatorKey: _exploreNavigatorKey,
          routes: [
            GoRoute(
              path: '/explore',
              name: 'explore',
              pageBuilder: (context, state) =>
                  const NoTransitionPage(child: ExplorePage()),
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
        labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
        onDestinationSelected: (index) {
          navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          );
        },
        destinations: const [
          NavigationDestination(icon: Icon(LucideIcons.home), label: 'Home'),
          NavigationDestination(
            icon: Icon(LucideIcons.compass),
            label: 'Explore',
          ),
          NavigationDestination(
            icon: Icon(LucideIcons.blocks),
            label: 'Extensions',
          ),
          NavigationDestination(
            icon: Icon(LucideIcons.bookmark),
            label: 'Bookmarks',
          ),
          NavigationDestination(
            icon: Icon(LucideIcons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}

class _AnimatedBranchContainer extends StatefulWidget {
  const _AnimatedBranchContainer({
    required this.currentIndex,
    required this.children,
  });

  final int currentIndex;
  final List<Widget> children;

  @override
  State<_AnimatedBranchContainer> createState() =>
      _AnimatedBranchContainerState();
}

class _AnimatedBranchContainerState extends State<_AnimatedBranchContainer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      value: 1,
    );
    final curve = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _fadeAnimation = curve;
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0.025, 0),
      end: Offset.zero,
    ).animate(curve);
  }

  @override
  void didUpdateWidget(covariant _AnimatedBranchContainer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        for (var index = 0; index < widget.children.length; index++)
          Positioned.fill(
            child: Offstage(
              offstage: index != widget.currentIndex,
              child: TickerMode(
                enabled: index == widget.currentIndex,
                child: index == widget.currentIndex
                    ? FadeTransition(
                        opacity: _fadeAnimation,
                        child: SlideTransition(
                          position: _slideAnimation,
                          child: widget.children[index],
                        ),
                      )
                    : widget.children[index],
              ),
            ),
          ),
      ],
    );
  }
}
