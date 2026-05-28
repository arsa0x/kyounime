import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:kyounime/features/bookmark/screen/bookmark_screen.dart';
import 'package:kyounime/features/detail/screen/detail_screen.dart';
import 'package:kyounime/features/home/screen/home_screen.dart';
import 'package:kyounime/features/more/screen/more_screen.dart';
import 'package:kyounime/features/explore/screen/explore_screen.dart';
import 'package:kyounime/features/download/screen/download_screen.dart';
import 'package:kyounime/core/widgets/bottom_navbar.dart';
import 'package:kyounime_scraper/core/models/anime_item.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();

final GoRouter appRouter = GoRouter(
  initialLocation: '/',
  navigatorKey: _rootNavigatorKey,
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        return Scaffold(
          body: navigationShell,
          bottomNavigationBar: BottomNavbar(navigationShell: navigationShell),
        );
      },
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/explore',
              builder: (context, state) => const ExploreScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/bookmark',
              builder: (context, state) => const BookmarkScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/download',
              builder: (context, state) => const DownloadScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/more',
              builder: (context, state) => const MoreScreen(),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: '/detail/:url',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) {
        final item = state.extra as AnimeItem;
        return DetailScreen(item: item);
      },
    ),
  ],
);
