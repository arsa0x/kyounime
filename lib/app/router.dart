import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:kyounime/app/routes/app_route_names.dart';
import 'package:kyounime/app/routes/app_route_paths.dart';
import 'package:kyounime/features/anime/anime.dart';
import 'package:kyounime/features/anime/anime_routes.dart';
import 'package:kyounime/features/anime/pages/anime_search_page.dart';
import 'package:kyounime/features/bookmark/bookmark.dart';
import 'package:kyounime/features/home/home.dart';
import 'package:kyounime/features/manga/manga.dart';
import 'package:kyounime/features/settings/settings.dart';
import 'package:kyounime/features/user/user.dart';
import 'package:kyounime/features/plugins/pages/plugins_page.dart';

import 'app.dart';

final router = GoRouter(
  initialLocation: AppRoutePaths.home,
  routes: [
    // Full-screen routes share the root navigator. In particular, opening
    // anime details from Search must not push from the root navigator into
    // a StatefulShellBranch navigator.
    GoRoute(
      name: AppRouteNames.search,
      path: AppRoutePaths.search,
      builder: (context, state) => const AnimeSearchPage(),
    ),
    GoRoute(
      path: AppRoutePaths.plugins,
      builder: (context, state) => const PluginsPage(),
    ),
    GoRoute(
      name: AppRouteNames.sourceSettings,
      path: AppRoutePaths.sourceSettings,
      builder: (context, state) => const SourceSettingsPage(),
    ),
    ...buildAnimeRoutes(),
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        return App(navigationShell: navigationShell);
      },
      branches: [
        // Branch order must match the bottom-navigation item order in App.
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutePaths.manga,
              builder: (context, state) => const Manga(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              name: AppRouteNames.anime,
              path: AppRoutePaths.anime,
              builder: (context, state) => const Anime(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutePaths.home,
              builder: (context, state) => const Home(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutePaths.bookmark,
              builder: (context, state) => const Bookmark(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutePaths.user,
              builder: (context, state) => const User(),
            ),
          ],
        ),
      ],
    ),
  ],
  errorBuilder: (context, state) {
    return Scaffold(
      appBar: AppBar(title: const Text('Page not found')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            state.error?.toString() ?? 'The requested page could not be found.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  },
);
