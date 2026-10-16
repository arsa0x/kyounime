import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:kyounime/app/routes/app_route_names.dart';
import 'package:kyounime/app/routes/app_route_paths.dart';
import 'package:kyounime/features/anime/anime.dart';
import 'package:kyounime/features/anime/pages/anime_detail_page.dart';
import 'package:kyounime/features/anime/pages/stream/anime_stream_page.dart';
import 'package:kyounime_scraper/kyounime_anime.dart';

/// Builds the anime tab's navigation branch.
///
/// Keep anime detail and episode routes nested here so they belong to the
/// anime branch of the indexed shell and preserve the tab's navigation stack.
StatefulShellBranch buildAnimeBranch() {
  return StatefulShellBranch(
    routes: [
      GoRoute(
        name: AppRouteNames.anime,
        path: AppRoutePaths.anime,
        builder: (context, state) => const Anime(),
        routes: [
          GoRoute(
            name: AppRouteNames.animeDetail,
            path: AppRoutePaths.animeDetail,
            builder: (context, state) {
              final sourceName = state.pathParameters['source'];
              final id = state.pathParameters['id'];

              final source = sourceName == null
                  ? null
                  : _tryParseAnimeSource(sourceName);

              if (source == null || id == null || id.isEmpty) {
                return const _InvalidAnimeRoutePage();
              }

              return AnimeDetailPage(source: source, id: id);
            },
            routes: [
              GoRoute(
                name: AppRouteNames.animeWatch,
                path: AppRoutePaths.animeWatch,
                builder: (context, state) {
                  final episodeId = state.pathParameters['episodeId'];
                  final detail = state.extra;

                  if (episodeId == null ||
                      episodeId.isEmpty ||
                      detail is! AnimeDetailModel) {
                    return const _InvalidAnimeRoutePage(
                      message:
                          'This episode could not be opened directly. '
                          'Open it from an anime detail page instead.',
                    );
                  }

                  final index =
                      int.tryParse(state.uri.queryParameters['index'] ?? '') ??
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
  );
}

AnimeSourceKind? _tryParseAnimeSource(String value) {
  for (final source in AnimeSourceKind.values) {
    if (source.name == value) return source;
  }
  return null;
}

class _InvalidAnimeRoutePage extends StatelessWidget {
  const _InvalidAnimeRoutePage({
    this.message = 'The requested anime route is invalid.',
  });

  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Unable to open page')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(message, textAlign: TextAlign.center),
        ),
      ),
    );
  }
}
