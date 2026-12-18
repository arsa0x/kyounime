import 'dart:async';

import 'package:flutter/services.dart';
import 'package:kyounime/core/extensions/content_failure.dart';
import 'package:go_router/go_router.dart';
import 'package:kyounime/features/player/player_page.dart';
import 'package:kyounime/features/bookmarks/data/bookmark_repository.dart';
import 'package:kyounime/features/progress/data/content_progress.dart';
import 'package:kyounime/features/progress/data/content_progress_repository.dart';
import 'package:kyounime/features/reader/reader_page.dart';
import 'package:kyounime/shared/theme/app_colors.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

import 'package:kyounime/features/content/controllers/content_details_controller.dart';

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
  ContentProgress? _latestProgress;
  bool _isBookmarked = false;
  bool _bookmarkBusy = false;
  bool get isManga => widget.contentKind == rust.ContentKind.manga;

  @override
  void initState() {
    super.initState();
    controller = ContentDetailsController(
      extensionId: widget.extensionId,
      contentId: widget.contentId,
    );
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    await controller.initialize();
    await Future.wait([_refreshLatestProgress(), _refreshBookmarkState()]);
  }

  Future<void> _refreshBookmarkState() async {
    try {
      final saved = await BookmarkRepository.instance.contains(
        contentKind: widget.contentKind,
        extensionId: widget.extensionId,
        contentId: widget.contentId,
      );
      if (mounted) setState(() => _isBookmarked = saved);
    } catch (_) {
      // Bookmark availability should not block opening content details.
    }
  }

  Future<void> _toggleBookmark(rust.ContentDetails details) async {
    if (_bookmarkBusy) return;
    setState(() => _bookmarkBusy = true);
    try {
      if (_isBookmarked) {
        await BookmarkRepository.instance.remove(
          contentKind: widget.contentKind,
          extensionId: widget.extensionId,
          contentId: widget.contentId,
        );
      } else {
        await BookmarkRepository.instance.add(
          contentKind: widget.contentKind,
          extensionId: widget.extensionId,
          contentId: widget.contentId,
          title: details.title,
          poster: details.poster,
          url: details.url,
        );
      }
      if (!mounted) return;
      setState(() => _isBookmarked = !_isBookmarked);
      _showMessage(
        _isBookmarked ? 'Added to your library.' : 'Removed from your library.',
      );
    } catch (error) {
      if (mounted) _showMessage('Could not update bookmark: $error');
    } finally {
      if (mounted) setState(() => _bookmarkBusy = false);
    }
  }

  Future<void> _refreshLatestProgress() async {
    try {
      final progress = await ContentProgressRepository.instance
          .getLatestForContent(
            extensionId: widget.extensionId,
            contentId: widget.contentId,
            kind: isManga ? ProgressKind.read : ProgressKind.watch,
          );
      if (mounted) setState(() => _latestProgress = progress);
    } catch (_) {
      if (mounted) setState(() => _latestProgress = null);
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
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
    final entryTitle =
        episode.title ??
        (episode.number == null
            ? (isManga ? 'Chapter' : 'Episode')
            : '${isManga ? 'Chapter' : 'Episode'} ${episode.number}');
    await _openEntry(entryId: episode.id, entryTitle: entryTitle);
  }

  Future<void> _openProgress() async {
    final progress = _latestProgress;
    if (progress == null) return;
    await _openEntry(
      entryId: progress.entryId,
      entryTitle: progress.entryTitle,
    );
  }

  Future<void> _openEntry({
    required String entryId,
    required String entryTitle,
  }) async {
    if (!mounted) return;

    final details = controller.details.value;
    final contentTitle = details?.title ?? 'Unknown title';

    if (isManga) {
      await context.pushNamed(
        'reader',
        pathParameters: {
          'extensionId': widget.extensionId,
          'contentId': widget.contentId,
          'chapterId': entryId,
        },
        queryParameters: {
          'contentTitle': contentTitle,
          'chapterTitle': entryTitle,
        },
        extra: ReaderRouteArguments(
          extensionId: widget.extensionId,
          contentId: widget.contentId,
          chapterId: entryId,
          contentTitle: contentTitle,
          chapterTitle: entryTitle,
        ),
      );
    } else {
      await context.pushNamed(
        'player',
        pathParameters: {
          'extensionId': widget.extensionId,
          'contentId': widget.contentId,
          'episodeId': entryId,
        },
        queryParameters: {
          'contentTitle': contentTitle,
          'episodeTitle': entryTitle,
        },
        extra: PlayerRouteArguments(
          extensionId: widget.extensionId,
          contentId: widget.contentId,
          episodeId: entryId,
          contentTitle: contentTitle,
          episodeTitle: entryTitle,
        ),
      );
    }

    if (mounted) {
      try {
        await ContentProgressRepository.instance.flush();
      } catch (_) {
        // A progress write failure should not block returning to details.
      }
      await _refreshLatestProgress();
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SignalBuilder(
          builder: (context) {
            final details = controller.details.value;

            if (controller.isLoading.value && details == null) {
              return const Center(child: CircularProgressIndicator());
            }

            if (details == null) {
              final failure = controller.error.value;
              return DetailsFailurePanel(
                message: failure?.toString() ?? 'Content not found.',
                onRetry: failure is ContentFailure && !failure.retryable
                    ? null
                    : _initialize,
              );
            }

            final extension = controller.extension.value;
            final kindLabel = isManga ? 'Manga' : 'Anime';
            final progress = _latestProgress;
            final canContinue =
                progress != null &&
                !progress.isCompleted &&
                details.episodes.any((entry) => entry.id == progress.entryId);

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
                    isBookmarked: _isBookmarked,
                    isBookmarkLoading: _bookmarkBusy,
                    onBookmark: () => _toggleBookmark(details),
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
                                    : canContinue
                                    ? _openProgress
                                    : _openFirstEntry,
                                icon: Icon(
                                  isManga
                                      ? Icons.menu_book_rounded
                                      : Icons.play_arrow_rounded,
                                ),
                                label: Text(
                                  canContinue
                                      ? 'Continue'
                                      : isManga
                                      ? 'Read now'
                                      : 'Watch now',
                                ),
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
      ),
    );
  }
}
