import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:kyounime/features/save/screen/save_screen.dart';
import 'package:kyounime/features/detail/screen/detail_screen.dart';
import 'package:kyounime/features/home/screen/home_screen.dart';
import 'package:kyounime/features/more/screen/more_screen.dart';
import 'package:kyounime/features/explore/screen/explore_screen.dart';
import 'package:kyounime/features/download/screen/download_screen.dart';
import 'package:kyounime/core/widgets/bottom_navbar.dart';
import 'package:kyounime/features/search/pages/genre_result.dart';
import 'package:kyounime/features/search/pages/query_result.dart';
import 'package:kyounime/features/search/screen/search_screen.dart';
import 'package:kyounime_scraper/core/models/anime_item.dart';
import 'package:kyounime_scraper/core/models/anime_source.dart';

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

    GoRoute(
      path: '/search',
      parentNavigatorKey: _rootNavigatorKey,
      routes: [
        GoRoute(
          path: "/genre",
          builder: (context, state) {
            final (String, String, AnimeSource) genre =
                state.extra as (String, String, AnimeSource);
            return GenreResult(id: genre.$1, label: genre.$2, source: genre.$3);
          },
        ),
        GoRoute(
          path: "/query",
          builder: (context, state) {
            final (String, AnimeSource) extra =
                state.extra as (String, AnimeSource);
            return QueryResult(query: extra.$1, source: extra.$2);
          },
        ),
      ],
      builder: (context, state) {
        final source = state.extra as AnimeSource;
        return SearchScreen(source: source);
      },
    ),
  ],
);
