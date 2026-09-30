import 'package:kyounime/features/anime/anime.dart';
import 'package:kyounime/features/bookmark/bookmark.dart';
import 'package:kyounime/features/home/home.dart';
import 'package:kyounime/features/manga/manga.dart';
import 'package:kyounime/features/user/user.dart';

import './app.dart';

import 'package:go_router/go_router.dart';

final router = GoRouter(
  initialLocation: '/home',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        return App(navigationShell: navigationShell);
      },
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/anime', builder: (context, state) => const Anime()),
          ],
        ),

        StatefulShellBranch(
          routes: [
            GoRoute(path: '/manga', builder: (context, state) => const Manga()),
          ],
        ),

        StatefulShellBranch(
          routes: [
            GoRoute(path: '/home', builder: (context, state) => const Home()),
          ],
        ),

        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/bookmark',
              builder: (context, state) => const Bookmark(),
            ),
          ],
        ),

        StatefulShellBranch(
          routes: [
            GoRoute(path: '/user', builder: (context, state) => const User()),
          ],
        ),
      ],
    ),
  ],
);
