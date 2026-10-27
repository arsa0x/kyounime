import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:kyounime/app/app.dart';
import 'package:kyounime/features/anime_page.dart';
import 'package:kyounime/features/extension/extension_page.dart';
import 'package:kyounime/features/home_page.dart';
import 'package:kyounime/features/manga_page.dart';
import 'package:kyounime/features/profile_page.dart';

class AppRouter {
  static const String homePath = "/home";
  static const String home = "home";

  static const String extensionPath = "/extension";
  static const String extension = "extension";

  static const String animePath = "/anime";
  static const String anime = "anime";

  static const String mangaPath = "/manga";
  static const String manga = "manga";

  static const String profilePath = "/profile";
  static const String profile = "profile";
}

final router = GoRouter(
  initialLocation: AppRouter.homePath,
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (_, _, navigationShell) => App(navigationShell: navigationShell),
      branches: [
        // =========================================
        //                   HOME
        // =========================================
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRouter.homePath,
              name: AppRouter.home,
              builder: (_, _) => const HomePage(),
            ),
          ],
        ),
        // =========================================
        //                  EXTENSION
        // =========================================
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRouter.extensionPath,
              name: AppRouter.extension,
              builder: (_, _) => const ExtensionPage(),
            ),
          ],
        ),
        // =========================================
        //                   ANIME
        // =========================================
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRouter.animePath,
              name: AppRouter.anime,
              builder: (_, _) => const AnimePage(),
            ),
          ],
        ),
        // =========================================
        //                  MANGA
        // =========================================
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRouter.mangaPath,
              name: AppRouter.manga,
              builder: (_, _) => const MangaPage(),
            ),
          ],
        ),
        // =========================================
        //                  PROFILE
        // =========================================
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRouter.profilePath,
              name: AppRouter.profile,
              builder: (_, _) => const ProfilePage(),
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
