import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kyounime/core/extensions/string.dart';
import 'package:kyounime/domain/models/anime_model.dart';
import 'package:kyounime/domain/models/source_kind.dart';
import 'package:kyounime/providers/anime_repository_provider.dart';
import 'package:kyounime/widgets/skeleton.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

/// TEMPORARY: public sample video used while the sources have no stream
/// support yet. Replace the body of [_AnimeWatchPageState._openEpisode] with
/// the real stream resolution once it exists, then delete this constant.
const _demoStreamUrl =
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4';

class AnimeWatchPage extends ConsumerStatefulWidget {
  const AnimeWatchPage({
    super.key,
    required this.source,
    required this.id,
    this.episodeIndex = 0,
  });

  final AnimeSourceKind source;
  final String id;

  /// Position of the episode in `AnimeDetailModel.episode.items`.
  ///
  /// The episode model has no id of its own yet, so the list position is the
  /// only stable reference the UI has.
  final int episodeIndex;

  @override
  ConsumerState<AnimeWatchPage> createState() => _AnimeWatchPageState();
}

class _AnimeWatchPageState extends ConsumerState<AnimeWatchPage> {
  late final Player _player = Player();
  late final VideoController _videoController = VideoController(_player);

  StreamSubscription<String>? _errorSub;

  late int _index = widget.episodeIndex;
  String? _playbackError;

  AnimeDetailFetchParam get _params =>
      AnimeDetailFetchParam(id: widget.id, kind: widget.source);

  @override
  void initState() {
    super.initState();

    _errorSub = _player.stream.error.listen((message) {
      if (!mounted) return;

      setState(() => _playbackError = message);
    });

    _openEpisode();
  }

  @override
  void dispose() {
    _errorSub?.cancel();
    _player.dispose();
    super.dispose();
  }

  Future<void> _openEpisode() async {
    // TODO(stream): resolve the real stream for the selected episode here
    // (source -> VideoReference -> VideoExtractor -> VideoStream) and pass its
    // url and headers to Media(...). Until then every episode plays the demo.
    await _player.open(Media(_demoStreamUrl));
  }

  void _retry() {
    setState(() => _playbackError = null);
    _openEpisode();
  }

  void _select(int index) {
    if (index == _index) return;

    setState(() {
      _index = index;
      _playbackError = null;
    });

    _openEpisode();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final asyncDetail = ref.watch(detailAnimeProvider(_params));

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _buildTopBar(colors, asyncDetail.value),
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Video(controller: _videoController),
            ),
            if (_playbackError != null) _buildPlaybackError(colors),
            Expanded(
              child: asyncDetail.when(
                loading: () => _buildLoading(colors),
                error: (error, stackTrace) {
                  debugPrint(
                    'Watch page detail error: '
                    '${widget.source} ${widget.id}\n$error',
                  );

                  return _buildDetailError(colors);
                },
                data: (detail) => _buildContent(colors, detail),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(ColorScheme colors, AnimeDetailModel? detail) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 14, 4),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back',
            onPressed: () => context.pop(),
            icon: const Icon(LucideIcons.chevronLeft, size: 22),
          ),
          Expanded(
            child: Text(
              detail?.title ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: colors.onSurface,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlaybackError(ColorScheme colors) {
    return Container(
      width: double.infinity,
      color: colors.errorContainer,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          Icon(LucideIcons.circleAlert, size: 16, color: colors.error),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Playback failed. $_playbackError',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: colors.onErrorContainer, fontSize: 11),
            ),
          ),
          TextButton(onPressed: _retry, child: const Text('Retry')),
        ],
      ),
    );
  }

  Widget _buildLoading(ColorScheme colors) {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          skeleton(
            width: 140,
            height: 14,
            rounded: 6,
            color: colors.surfaceContainerHighest,
          ),
          skeleton(
            width: double.infinity,
            height: 20,
            rounded: 6,
            color: colors.surfaceContainerHighest,
          ),
          skeleton(
            width: double.infinity,
            height: 40,
            rounded: 10,
            color: colors.surfaceContainerLow,
          ),
          for (var i = 0; i < 4; i++)
            skeleton(
              width: double.infinity,
              height: 48,
              rounded: 10,
              color: colors.surfaceContainerLow,
            ),
        ],
      ),
    );
  }

  Widget _buildDetailError(ColorScheme colors) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_outlined,
              size: 32,
              color: colors.onSurfaceVariant,
            ),
            const SizedBox(height: 10),
            Text(
              'Failed to load episodes',
              style: TextStyle(
                color: colors.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.tonal(
              onPressed: () => ref.invalidate(detailAnimeProvider(_params)),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(ColorScheme colors, AnimeDetailModel detail) {
    final episodes = detail.episode.items;

    if (episodes.isEmpty) {
      return Center(
        child: Text(
          'No episodes available yet.',
          style: TextStyle(color: colors.onSurfaceVariant, fontSize: 13),
        ),
      );
    }

    final current = _index.clamp(0, episodes.length - 1).toInt();

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: _buildNowPlaying(colors, detail, episodes, current),
        ),
        SliverPadding(
          padding: const EdgeInsets.only(bottom: 24),
          sliver: SliverList.builder(
            itemCount: episodes.length,
            itemBuilder: (context, index) => _buildEpisodeTile(
              colors,
              episodes[index],
              index,
              isCurrent: index == current,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNowPlaying(
    ColorScheme colors,
    AnimeDetailModel detail,
    List<AnimeEpisodeModel> episodes,
    int current,
  ) {
    final episode = episodes[current];

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          Row(
            spacing: 6,
            children: [
              _badge(colors, detail.source.name.capitalize()),
              _badge(colors, 'Demo stream', highlighted: true),
            ],
          ),
          Text(
            episode.title,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: colors.onSurface,
              fontSize: 16,
              fontWeight: FontWeight.w700,
              height: 1.3,
            ),
          ),
          Text(
            'Episode ${current + 1} of ${episodes.length}',
            style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12),
          ),
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: current > 0 ? () => _select(current - 1) : null,
                  icon: const Icon(Icons.skip_previous_rounded, size: 18),
                  label: const Text('Previous'),
                ),
              ),
              Expanded(
                child: FilledButton.icon(
                  onPressed: current < episodes.length - 1
                      ? () => _select(current + 1)
                      : null,
                  icon: const Icon(Icons.skip_next_rounded, size: 18),
                  label: const Text('Next'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Episodes',
            style: TextStyle(
              color: colors.onSurface,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _badge(ColorScheme colors, String label, {bool highlighted = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: highlighted ? Colors.transparent : colors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: highlighted ? colors.primary : colors.outlineVariant,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: highlighted ? colors.primary : colors.onSurfaceVariant,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildEpisodeTile(
    ColorScheme colors,
    AnimeEpisodeModel episode,
    int index, {
    required bool isCurrent,
  }) {
    return InkWell(
      onTap: () => _select(index),
      child: Container(
        color: isCurrent
            ? colors.primaryContainer.withValues(alpha: 0.35)
            : Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isCurrent ? colors.primary : colors.primaryContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: isCurrent
                  ? Icon(
                      Icons.play_arrow_rounded,
                      size: 20,
                      color: colors.onPrimary,
                    )
                  : Text(
                      '${index + 1}',
                      style: TextStyle(
                        color: colors.onPrimaryContainer,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                spacing: 3,
                children: [
                  Text(
                    episode.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isCurrent ? colors.primary : colors.onSurface,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      height: 1.3,
                    ),
                  ),
                  Text(
                    isCurrent ? 'Now playing' : 'Episode ${index + 1}',
                    style: TextStyle(
                      color: colors.onSurfaceVariant,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
