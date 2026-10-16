import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:kyounime/app/routes/app_route_names.dart';
import 'package:kyounime/app/routes/app_route_paths.dart';
import 'package:kyounime/features/anime/anime_routes.dart';
import 'package:kyounime/features/anime/pages/anime_search_page.dart';
import 'package:kyounime/features/bookmark/bookmark.dart';
import 'package:kyounime/features/home/home.dart';
import 'package:kyounime/features/manga/manga.dart';
import 'package:kyounime/features/settings/settings.dart';
import 'package:kyounime/features/user/user.dart';

import 'app.dart';

final router = GoRouter(
  initialLocation: AppRoutePaths.home,
  routes: [
    // Standalone pages are outside the tab shell, so opening them does not
    // change the selected bottom-navigation destination.
    GoRoute(
      name: AppRouteNames.search,
      path: AppRoutePaths.search,
      builder: (context, state) => const AnimeSearchPage(),
    ),
    GoRoute(
      name: AppRouteNames.sourceSettings,
      path: AppRoutePaths.sourceSettings,
      builder: (context, state) => const SourceSettingsPage(),
    ),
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
        buildAnimeBranch(),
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
