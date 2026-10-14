import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kyounime/core/extensions/string.dart';
import 'package:kyounime_scraper/kyounime_anime.dart';
import 'package:kyounime/features/anime/pages/stream/_select_mirror.dart';
import 'package:kyounime/features/anime/pages/stream/_video_player.dart';
import 'package:kyounime/providers/anime_repository_provider.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class AnimeStreamPage extends ConsumerStatefulWidget {
  const AnimeStreamPage({
    super.key,
    required this.detail,
    required this.episodeId,
    required this.index,
  });

  final String episodeId;
  final AnimeDetailModel detail;
  final int index;

  @override
  ConsumerState<AnimeStreamPage> createState() => _AnimeStreamPageState();
}

class _AnimeStreamPageState extends ConsumerState<AnimeStreamPage> {
  VideoSourceModel? _selectedSource;
  VideoStreamModel? _resolvedStream;
  bool _isResolving = false;
  Object? _resolveError;
  int _resolveRequestId = 0;

  AnimeStreamFetchParam get _params => AnimeStreamFetchParam(
    episodeId: widget.episodeId,
    kind: widget.detail.source,
    index: widget.index,
  );

  Future<void> _playSelectedSource() async {
    final source = _selectedSource;
    if (source == null || _isResolving) return;

    final requestId = ++_resolveRequestId;
    setState(() {
      _isResolving = true;
      _resolveError = null;
      _resolvedStream = null;
    });

    try {
      final stream = await ref
          .read(animeRepositoryProvider)
          .resolveStream(
            kind: widget.detail.source,
            streamSource: source,
            episodeUrl: widget.episodeId,
          );
      if (!mounted || requestId != _resolveRequestId) return;
      setState(() => _resolvedStream = stream);
    } catch (error) {
      if (!mounted || requestId != _resolveRequestId) return;
      setState(() => _resolveError = error);
    } finally {
      if (mounted && requestId == _resolveRequestId) {
        setState(() => _isResolving = false);
      }
    }
  }

  void _selectSource(VideoSourceModel source) {
    // Ignore an in-flight resolve result if the user changes server.
    _resolveRequestId++;
    setState(() {
      _selectedSource = source;
      _resolvedStream = null;
      _resolveError = null;
      _isResolving = false;
    });
    ref.read(selectedSourceProvider.notifier).select(source);
  }

  void _retrySources() =>
      ref.invalidate(getStreamSourcesAnimeProvider(_params));

  void _openEpisode(int index, List<AnimeEpisodeModel> episodes) {
    if (index < 0 || index >= episodes.length) return;
    context.goNamed(
      'anime_watch',
      pathParameters: {
        'source': widget.detail.source.name,
        'id': widget.detail.id,
        'episodeId': episodes[index].id,
      },
      queryParameters: {'index': '$index'},
      extra: widget.detail,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final episodes = widget.detail.episode.items;
    final foundIndex = episodes.indexWhere(
      (episode) => episode.id == widget.episodeId,
    );
    final currentIndex =
        (foundIndex >= 0
                ? foundIndex
                : widget.index.clamp(
                    0,
                    episodes.isEmpty ? 0 : episodes.length - 1,
                  ))
            .toInt();
    final streamSources = ref.watch(getStreamSourcesAnimeProvider(_params));

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _buildTopBar(context, colors),
            _buildPlayer(),
            Expanded(
              child: streamSources.when(
                loading: () => _buildLoading(colors),
                error: (error, stackTrace) => _buildSourcesError(colors),
                data: (stream) => _buildContent(
                  colors,
                  stream.sources,
                  episodes,
                  currentIndex,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context, ColorScheme colors) {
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
              widget.detail.title,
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

  Widget _buildPlayer() {
    final stream = _resolvedStream;
    if (stream != null) {
      return AnimeVideoPlayer(
        key: ValueKey('${stream.url}:${stream.headers.hashCode}'),
        stream: stream,
      );
    }

    return AspectRatio(
      aspectRatio: 16 / 9,
      child: ColoredBox(
        color: Colors.black,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _resolveError == null
                    ? LucideIcons.play
                    : LucideIcons.circleAlert,
                color: Colors.white70,
                size: 38,
              ),
              const SizedBox(height: 8),
              Text(
                _resolveError == null
                    ? 'Pilih server untuk mulai menonton'
                    : 'Video gagal dimuat',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLoading(ColorScheme colors) {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        _skeleton(colors, 132, 14),
        const SizedBox(height: 12),
        _skeleton(colors, double.infinity, 22),
        const SizedBox(height: 8),
        _skeleton(colors, 110, 12),
        const SizedBox(height: 20),
        _skeleton(colors, 150, 16),
        const SizedBox(height: 10),
        _skeleton(colors, double.infinity, 52),
      ],
    );
  }

  Widget _skeleton(ColorScheme colors, double width, double height) => Align(
    alignment: Alignment.centerLeft,
    child: Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: colors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(7),
      ),
    ),
  );

  Widget _buildSourcesError(ColorScheme colors) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              LucideIcons.cloudOff,
              size: 32,
              color: colors.onSurfaceVariant,
            ),
            const SizedBox(height: 10),
            Text(
              'Gagal mengambil daftar server',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colors.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.tonal(
              onPressed: _retrySources,
              child: const Text('Coba lagi'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(
    ColorScheme colors,
    List<VideoSourceModel> sources,
    List<AnimeEpisodeModel> episodes,
    int currentIndex,
  ) {
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: _buildNowPlaying(colors, episodes, currentIndex),
        ),
        SliverToBoxAdapter(child: _buildMirrorPanel(colors, sources)),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 20, 14, 10),
            child: Row(
              children: [
                Container(
                  width: 3,
                  height: 18,
                  decoration: BoxDecoration(
                    color: colors.primary,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Episodes',
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                Text(
                  '${episodes.length} total',
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (episodes.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                'No episodes available yet.',
                style: TextStyle(color: colors.onSurfaceVariant),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.only(bottom: 24),
            sliver: SliverList.builder(
              itemCount: episodes.length,
              itemBuilder: (context, index) => _buildEpisodeTile(
                colors,
                episodes[index],
                index,
                isCurrent: index == currentIndex,
                onTap: () => _openEpisode(index, episodes),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildNowPlaying(
    ColorScheme colors,
    List<AnimeEpisodeModel> episodes,
    int currentIndex,
  ) {
    final episode =
        episodes.isNotEmpty &&
            currentIndex >= 0 &&
            currentIndex < episodes.length
        ? episodes[currentIndex]
        : null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _badge(colors, widget.detail.source.name.capitalize()),
              _badge(
                colors,
                'Episode ${episodes.isEmpty ? widget.index + 1 : currentIndex + 1}${episodes.isEmpty ? '' : ' of ${episodes.length}'}',
                highlighted: true,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            episode?.title ?? widget.detail.title,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: colors.onSurface,
              fontSize: 17,
              fontWeight: FontWeight.w700,
              height: 1.3,
            ),
          ),
          if (episode?.duration != null) ...[
            const SizedBox(height: 4),
            Text(
              _formatDuration(episode!.duration!),
              style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12),
            ),
          ],
          if (episodes.isNotEmpty) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: currentIndex > 0
                        ? () => _openEpisode(currentIndex - 1, episodes)
                        : null,
                    icon: const Icon(Icons.skip_previous_rounded, size: 18),
                    label: const Text('Previous'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: currentIndex < episodes.length - 1
                        ? () => _openEpisode(currentIndex + 1, episodes)
                        : null,
                    icon: const Icon(Icons.skip_next_rounded, size: 18),
                    label: const Text('Next'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMirrorPanel(ColorScheme colors, List<VideoSourceModel> sources) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: colors.outlineVariant.withValues(alpha: 0.55),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(LucideIcons.settings2, size: 17, color: colors.primary),
                const SizedBox(width: 8),
                Text(
                  'Playback source',
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (sources.isEmpty)
              Text(
                'No servers are available for this episode.',
                style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12),
              )
            else
              SelectMirror(
                sources: sources,
                initialSource: _selectedSource,
                onSelected: _selectSource,
              ),
            if (_resolveError != null) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colors.errorContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Gagal memuat video: $_resolveError',
                  style: TextStyle(
                    color: colors.onErrorContainer,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _isResolving || _selectedSource == null
                    ? null
                    : _playSelectedSource,
                icon: _isResolving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(LucideIcons.play, size: 18),
                label: Text(_isResolving ? 'Memuat video...' : 'Tonton'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _badge(ColorScheme colors, String label, {bool highlighted = false}) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: highlighted
              ? colors.primary.withValues(alpha: 0.10)
              : colors.surfaceContainerHigh,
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

  Widget _buildEpisodeTile(
    ColorScheme colors,
    AnimeEpisodeModel episode,
    int index, {
    required bool isCurrent,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: isCurrent ? null : onTap,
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
                      (index + 1).toString(),
                      style: TextStyle(
                        color: colors.onPrimaryContainer,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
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
            ),
            if (episode.duration != null) ...[
              const SizedBox(width: 8),
              Text(
                _formatDuration(episode.duration!),
                style: TextStyle(color: colors.onSurfaceVariant, fontSize: 10),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _formatDuration(Duration duration) =>
      '${duration.inMinutes}:${duration.inSeconds.remainder(60).toString().padLeft(2, '0')}';
}
