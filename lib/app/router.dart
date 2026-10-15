import 'package:kyounime_scraper/kyounime_anime.dart';
import 'package:kyounime/features/anime/anime.dart';
import 'package:kyounime/features/bookmark/bookmark.dart';
import 'package:kyounime/features/anime/pages/anime_detail_page.dart';
import 'package:kyounime/features/anime/pages/stream/anime_stream_page.dart';
import 'package:kyounime/features/anime/pages/anime_search_page.dart';
import 'package:kyounime/features/home/home.dart';
import 'package:kyounime/features/manga/manga.dart';
import 'package:kyounime/features/user/user.dart';
import 'package:kyounime/features/settings/settings.dart';

import './app.dart';

import 'package:go_router/go_router.dart';

final router = GoRouter(
  initialLocation: '/home',
  routes: [
    GoRoute(
      name: 'search',
      path: '/search',
      builder: (context, state) => const AnimeSearchPage(),
    ),
    GoRoute(
      name: 'source_settings',
      path: '/settings/source',
      builder: (context, state) => const SourceSettingsPage(),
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
                  routes: [
                    GoRoute(
                      name: 'anime_watch',
                      path: 'watch/:episodeId',
                      builder: (context, state) {
                        final episodeId = state.pathParameters['episodeId']!;
                        final detail = state.extra as AnimeDetailModel;
                        final index =
                            int.tryParse(
                              state.uri.queryParameters['index'] ?? '',
                            ) ??
                            0;

                        return AnimeStreamPage(
                          episodeId: episodeId,
                          detail: detail,
                          index: index,
                        );
                      },
                    ),
                  ],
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
