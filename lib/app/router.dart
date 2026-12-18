import 'package:kyounime/features/anime/anime_page.dart';
import 'package:kyounime/features/manga/manga_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:kyounime/features/bookmarks/bookmark_page.dart';
import 'package:kyounime/features/sources/catalog/extension_catalog_page.dart';
import 'package:kyounime/features/sources/manager/extension_page.dart';
import 'package:kyounime/features/sources/browse/content_source_page.dart';
import 'package:kyounime/features/details/content_details_page.dart';
import 'package:kyounime/features/player/player_page.dart';
import 'package:kyounime/features/reader/reader_page.dart';
import 'package:kyounime/features/sources/editor/extension_editor_page.dart';
import 'package:kyounime/features/more/more_page.dart';
import 'package:kyounime/features/more/settings_page.dart';
import 'package:kyounime/features/more/storage_page.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();
final _animeNavigatorKey = GlobalKey<NavigatorState>();
final _mangaNavigatorKey = GlobalKey<NavigatorState>();
final _extensionNavigatorKey = GlobalKey<NavigatorState>();
final _bookmarkNavigatorKey = GlobalKey<NavigatorState>();
final _moreNavigatorKey = GlobalKey<NavigatorState>();

final appRouter = GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: '/extensions',
  routes: [
    GoRoute(
      path: '/settings/storage',
      name: 'storage',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const StoragePage(),
    ),
    GoRoute(
      path: '/settings',
      name: 'settings',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const SettingsPage(),
    ),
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
          navigatorKey: _animeNavigatorKey,
          routes: [
            GoRoute(
              path: '/anime',
              name: 'anime',
              pageBuilder: (context, state) =>
                  const NoTransitionPage(child: AnimePage()),
            ),
          ],
        ),
        StatefulShellBranch(
          navigatorKey: _mangaNavigatorKey,
          routes: [
            GoRoute(
              path: '/manga',
              name: 'manga',
              pageBuilder: (context, state) =>
                  const NoTransitionPage(child: MangaPage()),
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
          navigatorKey: _moreNavigatorKey,
          routes: [
            GoRoute(
              path: '/more',
              name: 'more',
              pageBuilder: (context, state) =>
                  const NoTransitionPage(child: MorePage()),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: '/anime/search',
      name: 'anime-search',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => Container(),
    ),
    GoRoute(
      path: '/player/:extensionId/:contentId/:episodeId',
      name: 'player',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) {
        final previous = state.extra;
        return PlayerPage(
          arguments: PlayerRouteArguments(
            extensionId: state.pathParameters['extensionId']!,
            contentId: state.pathParameters['contentId']!,
            episodeId: state.pathParameters['episodeId']!,
            contentTitle: previous is PlayerRouteArguments
                ? previous.contentTitle
                : state.uri.queryParameters['contentTitle'] ??
                      state.pathParameters['contentId']!,
            episodeTitle: previous is PlayerRouteArguments
                ? previous.episodeTitle
                : state.uri.queryParameters['episodeTitle'] ??
                      state.pathParameters['episodeId']!,
          ),
        );
      },
    ),
    GoRoute(
      path: '/reader/:extensionId/:contentId/:chapterId',
      name: 'reader',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) {
        final previous = state.extra;
        return ReaderPage(
          arguments: ReaderRouteArguments(
            extensionId: state.pathParameters['extensionId']!,
            contentId: state.pathParameters['contentId']!,
            chapterId: state.pathParameters['chapterId']!,
            contentTitle: previous is ReaderRouteArguments
                ? previous.contentTitle
                : state.uri.queryParameters['contentTitle'] ??
                      state.pathParameters['contentId']!,
            chapterTitle: previous is ReaderRouteArguments
                ? previous.chapterTitle
                : state.uri.queryParameters['chapterTitle'] ??
                      state.pathParameters['chapterId']!,
          ),
        );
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
          // NavigationDestination(icon: Icon(LucideIcons.home), label: 'Home'),
          NavigationDestination(
            icon: Icon(Icons.video_library_outlined),
            selectedIcon: Icon(Icons.video_library),
            label: 'Anime',
          ),
          NavigationDestination(
            icon: Icon(Icons.library_books_outlined),
            selectedIcon: Icon(Icons.library_books),
            label: 'Manga',
          ),
          NavigationDestination(
            icon: Icon(Icons.extension_outlined),
            selectedIcon: Icon(Icons.extension),
            label: 'Sources',
          ),
          NavigationDestination(
            icon: Icon(Icons.bookmark_outline),
            selectedIcon: Icon(Icons.bookmark),
            label: 'Saved',
          ),
          NavigationDestination(
            icon: Icon(Icons.more_horiz),
            selectedIcon: Icon(Icons.more_horiz_outlined),
            label: 'More',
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
