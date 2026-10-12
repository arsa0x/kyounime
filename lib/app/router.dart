import 'package:kyounime/domain/models/source_kind.dart';
import 'package:kyounime/features/anime/anime.dart';
import 'package:kyounime/features/bookmark/bookmark.dart';
import 'package:kyounime/features/anime/pages/detail/anime_detail.dart';
import 'package:kyounime/features/anime/pages/watch/anime_watch.dart';
import 'package:kyounime/features/home/home.dart';
import 'package:kyounime/features/manga/manga.dart';
import 'package:kyounime/features/search/search_page.dart';
import 'package:kyounime/features/user/user.dart';

import './app.dart';

import 'package:go_router/go_router.dart';

final router = GoRouter(
  initialLocation: '/home',
  routes: [
    // Full-screen routes: they sit outside the shell, so no bottom bar.
    GoRoute(
      name: 'search',
      path: '/search',
      builder: (context, state) => const SearchPage(),
    ),
    GoRoute(
      name: 'anime_watch',
      path: '/watch/:source/:id',
      builder: (context, state) {
        final source = AnimeSourceKind.values.byName(
          state.pathParameters['source']!,
        );
        final id = state.pathParameters['id']!;
        final episodeIndex =
            int.tryParse(state.uri.queryParameters['episode'] ?? '') ?? 0;

        return AnimeWatchPage(
          source: source,
          id: id,
          episodeIndex: episodeIndex,
        );
      },
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        return App(navigationShell: navigationShell);
      },
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/manga',
              builder: (context, state) => const Manga(),
              routes: [],
            ),
          ],
        ),

        StatefulShellBranch(
          routes: [
            GoRoute(
              name: 'anime',
              path: '/anime',
              builder: (context, state) => const Anime(),
              routes: [
                GoRoute(
                  name: 'anime_detail',
                  path: "detail/:source/:id",
                  builder: (context, state) {
                    final source = AnimeSourceKind.values.byName(
                      state.pathParameters['source']!,
                    );
                    final id = state.pathParameters['id']!;

                    return AnimeDetailPage(source: source, id: id);
                  },
                ),
              ],
            ),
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
