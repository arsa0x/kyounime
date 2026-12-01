import 'dart:async';

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:kyounime/features/player/player_page.dart';
import 'package:kyounime/shared/theme/app_colors.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

import 'content_details_controller.dart';
import 'widgets/content_details_widgets.dart';
import 'widgets/content_episode_section.dart';

class ContentDetailsPage extends StatefulWidget {
  const ContentDetailsPage({
    required this.extensionId,
    required this.contentId,
    required this.contentKind,
    super.key,
  });

  final String extensionId;
  final String contentId;
  final rust.ContentKind contentKind;

  @override
  State<ContentDetailsPage> createState() => _ContentDetailsPageState();
}

class _ContentDetailsPageState extends State<ContentDetailsPage> {
  late final ContentDetailsController controller;
  bool get isManga => widget.contentKind == rust.ContentKind.manga;

  @override
  void initState() {
    super.initState();
    controller = ContentDetailsController(
      extensionId: widget.extensionId,
      contentId: widget.contentId,
    );
    unawaited(controller.initialize());
  }

  Future<void> _openFirstEntry() async {
    final entries =
        controller.details.value?.episodes ?? const <rust.Episode>[];
    if (entries.isEmpty) {
      _showMessage(
        isManga ? 'No chapters available yet.' : 'No episodes available yet.',
      );
      return;
    }
    await _openEpisode(entries.first);
  }

  Future<void> _openEpisode(rust.Episode episode) async {
    await controller.selectEpisode(episode);
    if (!mounted || isManga) return;

    if (controller.sourceError.value != null) {
      _showMessage(
        'Unable to load streaming sources: ${controller.sourceError.value}',
      );
      return;
    }

    final sources = controller.mediaSources.value;
    if (sources.isEmpty) {
      _showMessage('No streaming source is available for this episode.');
      return;
    }

    // Open the first available server directly. If it cannot be resolved,
    // the server list remains available below the episode list as a fallback.
    final resolved = await controller.resolveSource(sources.first);
    if (!mounted) return;
    if (resolved == null) {
      _showMessage(
        controller.resolveError.value?.toString() ??
            'Unable to resolve this stream.',
      );
      return;
    }

    final details = controller.details.value;
    final episodeTitle =
        episode.title ??
        (episode.number == null ? 'Episode' : 'Episode ${episode.number}');
    context.pushNamed(
      'player',
      extra: PlayerRouteArguments(
        sourceUrl: resolved.url,
        headers: resolved.headers,
        contentTitle: details?.title ?? 'Now playing',
        episodeTitle: episodeTitle,
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SignalBuilder(
        builder: (context) {
          final details = controller.details.value;

          if (controller.isLoading.value && details == null) {
            return const Center(child: CircularProgressIndicator());
          }

          if (details == null) {
            return DetailsFailurePanel(
              message:
                  controller.error.value?.toString() ?? 'Content not found.',
              onRetry: controller.initialize,
            );
          }

          final extension = controller.extension.value;
          final kindLabel = isManga ? 'Manga' : 'Anime';

          return SingleChildScrollView(
            key: PageStorageKey(
              'content-${widget.extensionId}-${widget.contentId}',
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ContentDetailsHero(
                  extensionId: widget.extensionId,
                  poster: details.poster,
                  banner: details.banner,
                  title: details.title,
                  kindLabel: kindLabel,
                  status: details.status,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (details.genres.isNotEmpty) ...[
                        Wrap(
                          spacing: 7,
                          runSpacing: 7,
                          children: [
                            for (final genre in details.genres)
                              ContentGenreChip(label: genre),
                          ],
                        ),
                        const SizedBox(height: 12),
                      ],
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: details.episodes.isEmpty
                                  ? null
                                  : _openFirstEntry,
                              icon: Icon(
                                isManga
                                    ? Icons.menu_book_rounded
                                    : Icons.play_arrow_rounded,
                              ),
                              label: Text(isManga ? 'Read now' : 'Watch now'),
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.mauve,
                                foregroundColor: AppColors.crust,
                                minimumSize: const Size.fromHeight(48),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          IconButton(
                            tooltip: 'Share content link',
                            onPressed: details.url == null
                                ? null
                                : () async {
                                    await Clipboard.setData(
                                      ClipboardData(text: details.url!),
                                    );
                                    if (context.mounted) {
                                      _showMessage('Link copied.');
                                    }
                                  },
                            icon: const Icon(Icons.ios_share_rounded),
                            style: IconButton.styleFrom(
                              minimumSize: const Size(48, 48),
                              backgroundColor: AppColors.surface0,
                              foregroundColor: AppColors.text,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      ContentOverviewSection(
                        description: details.description,
                        status: details.status,
                        genres: details.genres,
                        sourceName: extension?.name,
                        sourceUrl: details.url,
                        entryCount: details.episodes.length,
                        isManga: isManga,
                      ),
                      const SizedBox(height: 20),
                      ContentEpisodeSection(
                        extensionId: widget.extensionId,
                        controller: controller,
                        episodes: details.episodes,
                        isManga: isManga,
                        onSelect: _openEpisode,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

