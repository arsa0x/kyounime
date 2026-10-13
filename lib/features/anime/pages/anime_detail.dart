import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kyounime/core/extensions/string.dart';
import 'package:kyounime/domain/models/anime_model.dart';
import 'package:kyounime/domain/models/source_kind.dart';
import 'package:kyounime/providers/anime_repository_provider.dart';
import 'package:kyounime/widgets/image_network.dart';
import 'package:kyounime/widgets/skeleton.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

enum AnimeDetailTab { episodes, synopsis }

class AnimeDetailPage extends ConsumerStatefulWidget {
  const AnimeDetailPage({super.key, required this.source, required this.id});

  final AnimeSourceKind source;
  final String id;

  @override
  ConsumerState<AnimeDetailPage> createState() => _AnimeDetailState();
}

class _AnimeDetailState extends ConsumerState<AnimeDetailPage> {
  AnimeDetailTab selectedTab = AnimeDetailTab.episodes;

  AnimeDetailFetchParam get _params {
    return AnimeDetailFetchParam(id: widget.id, kind: widget.source);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final asyncDetail = ref.watch(detailAnimeProvider(_params));

    return SafeArea(
      child: asyncDetail.when(
        loading: () => _buildLoading(colors),
        error: (error, stackTrace) {
          debugPrint(
            'Anime detail error: '
            '${widget.source} ${widget.id}\n$error',
          );

          debugPrintStack(stackTrace: stackTrace);

          return _buildError(context, colors);
        },
        data: (detail) {
          return _buildContent(context, colors, detail);
        },
      ),
    );
  }

  Widget _buildLoading(ColorScheme colors) {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildPageHeader(colors),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: skeleton(
                width: double.infinity,
                height: 280,
                color: colors.surfaceContainerLow,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  spacing: 14,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: skeleton(
                        width: 108,
                        height: 156,
                        color: colors.surfaceContainerHighest,
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(
                          top: 14,
                          right: 14,
                          bottom: 14,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 10,
                          children: [
                            skeleton(
                              width: 90,
                              height: 20,
                              color: colors.surfaceContainerHighest,
                            ),
                            skeleton(
                              height: 24,
                              color: colors.surfaceContainerHighest,
                            ),
                            skeleton(
                              width: 150,
                              height: 16,
                              color: colors.surfaceContainerHighest,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: _panelDecoration(colors),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 14,
                children: [
                  skeleton(
                    width: 110,
                    height: 18,
                    color: colors.surfaceContainerHighest,
                  ),
                  skeleton(
                    width: double.infinity,
                    height: 34,
                    color: colors.surfaceContainer,
                  ),
                  skeleton(
                    width: double.infinity,
                    height: 34,
                    color: colors.surfaceContainer,
                  ),
                  skeleton(
                    width: 180,
                    height: 24,
                    color: colors.surfaceContainer,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildError(BuildContext context, ColorScheme colors) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(maxWidth: 360),
          padding: const EdgeInsets.all(20),
          decoration: _panelDecoration(colors),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: colors.errorContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  LucideIcons.circleAlert,
                  size: 24,
                  color: colors.onErrorContainer,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Failed to load anime details',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colors.onSurface,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Something went wrong while loading this anime.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colors.onSurfaceVariant,
                  fontSize: 12,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => context.pop(),
                      child: const Text('Back'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        ref.invalidate(detailAnimeProvider(_params));
                      },
                      icon: const Icon(LucideIcons.refreshCw, size: 16),
                      label: const Text('Retry'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    ColorScheme colors,
    AnimeDetailModel detail,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildPageHeader(colors),
          _buildHero(context, colors, detail),
          _buildInfo(context, colors, detail),
          _buildTabs(colors),
          _buildTabContent(context, colors, detail),
        ],
      ),
    );
  }

  Widget _buildPageHeader(ColorScheme colors) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
      child: Row(
        children: [
          _buildBackButton(),
          const Spacer(),
          _buildHeaderAction(
            colors,
            icon: LucideIcons.bookmark,
            tooltip: 'Bookmark',
            onPressed: () {},
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderAction(
    ColorScheme colors, {
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: colors.surfaceContainerLow,
        foregroundColor: colors.onSurfaceVariant,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.4)),
        ),
      ),
      icon: Icon(icon, size: 19),
    );
  }

  BoxDecoration _panelDecoration(ColorScheme colors) {
    return BoxDecoration(
      color: colors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.4)),
    );
  }

  Widget _buildBackButton() {
    return IconButton(
      tooltip: 'Back',
      onPressed: () => context.pop(),
      style: IconButton.styleFrom(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
        foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: Theme.of(context).colorScheme.outlineVariant
                .withValues(alpha: 0.4),
          ),
        ),
      ),
      icon: const Icon(LucideIcons.chevronLeft, size: 19),
    );
  }

  Widget _buildHero(
    BuildContext context,
    ColorScheme colors,
    AnimeDetailModel detail,
  ) {
    return Container(
      height: 280,
      margin: const EdgeInsets.symmetric(horizontal: 14),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.4)),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (detail.banner != null)
            ImageNetwork(
              detail.banner!,
              source: detail.source,
              fit: BoxFit.cover,
            )
          else if (detail.poster != null)
            ImageNetwork(
              detail.poster!,
              source: detail.source,
              fit: BoxFit.cover,
            ),

          // BackdropFilter(
          //   filter: ImageFilter.blur(sigmaX: 3, sigmaY: 3),
          //   child: Container(color: colors.surface.withValues(alpha: 0.35)),
          // ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  colors.surface.withValues(alpha: 0.05),
                  colors.surface.withValues(alpha: 0.35),
                  colors.surface.withValues(alpha: 0.96),
                ],
              ),
            ),
          ),

          Positioned(
            left: 14,
            right: 14,
            bottom: 14,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: 14,
              children: [
                _buildPoster(colors, detail),

                Expanded(child: _buildHeroInfo(colors, detail)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfo(
    BuildContext context,
    ColorScheme colors,
    AnimeDetailModel detail,
  ) {
    final metadata = <(IconData, String, String)>[
      (LucideIcons.tv, 'Type', detail.type.name.capitalize()),
      (LucideIcons.calendar, 'Year', detail.year ?? ''),
      (LucideIcons.circleCheck, 'Status', detail.status.name.capitalize()),
      (LucideIcons.layers, 'Episodes', detail.totalEpisode?.toString() ?? ''),
      (LucideIcons.star, 'Rating', detail.rating ?? ''),
      (LucideIcons.database, 'Source', detail.source.name.capitalize()),
    ].where((item) => item.$3.trim().isNotEmpty).toList();

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 18),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: _panelDecoration(colors),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Row(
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
                  'Information',
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),

            LayoutBuilder(
              builder: (context, constraints) {
                final itemWidth = (constraints.maxWidth - 12) / 2;

                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final item in metadata)
                      SizedBox(
                        width: itemWidth,
                        child: _buildCompactInfo(
                          colors,
                          icon: item.$1,
                          label: item.$2,
                          value: item.$3,
                        ),
                      ),
                  ],
                );
              },
            ),

            if (detail.studio?.trim().isNotEmpty == true) ...[
              Divider(
                height: 1,
                color: colors.outlineVariant.withValues(alpha: 0.5),
              ),
              _buildCompactInfo(
                colors,
                icon: LucideIcons.clapperboard,
                label: 'Studio',
                value: detail.studio!.trim(),
              ),
            ],

            if (detail.genres.isNotEmpty) ...[
              Divider(
                height: 1,
                color: colors.outlineVariant.withValues(alpha: 0.5),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  Text(
                    'Genres',
                    style: TextStyle(
                      color: colors.onSurfaceVariant,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final genre in detail.genres)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: colors.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            genre.name,
                            style: TextStyle(
                              color: colors.onSurfaceVariant,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCompactInfo(
    ColorScheme colors, {
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 15, color: colors.primary),
        const SizedBox(width: 7),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(
                label,
                style: TextStyle(color: colors.onSurfaceVariant, fontSize: 10),
              ),
              Text(
                value,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.onSurface,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPoster(ColorScheme colors, AnimeDetailModel detail) {
    final poster = detail.poster;

    return SizedBox(
      width: 108,
      height: 156,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 12,
              offset: const Offset(2, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: poster == null
              ? _buildPlaceholderPoster(colors)
              : ImageNetwork(poster, source: detail.source, fit: BoxFit.cover),
        ),
      ),
    );
  }

  Widget _buildPlaceholderPoster(ColorScheme colors) {
    return Center(
      child: Icon(
        LucideIcons.imageOff,
        color: colors.onSurfaceVariant,
        size: 32,
      ),
    );
  }

  Widget _buildHeroInfo(ColorScheme colors, AnimeDetailModel detail) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 7,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _buildBadge(colors, detail.type.name, primary: true),
            _buildBadge(colors, detail.status.name),
          ],
        ),

        Text(
          detail.title,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: colors.onSurface,
            fontSize: 19,
            fontWeight: FontWeight.w700,
            height: 1.15,
          ),
        ),

        if (detail.alternativeTitle != null &&
            detail.alternativeTitle!.isNotEmpty)
          Text(
            detail.alternativeTitle!,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12),
          ),
      ],
    );
  }

  Widget _buildBadge(ColorScheme colors, String text, {bool primary = false}) {
    final background = primary
        ? colors.primaryContainer
        : colors.surfaceContainerHighest;

    final foreground = primary
        ? colors.onPrimaryContainer
        : colors.onSurfaceVariant;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          color: foreground,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildTabs(ColorScheme colors) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 0),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: _panelDecoration(colors),
        child: Row(
          children: [
            _buildTab(
              colors,
              tab: AnimeDetailTab.episodes,
              icon: LucideIcons.layers,
              label: 'Episodes',
            ),
            _buildTab(
              colors,
              tab: AnimeDetailTab.synopsis,
              icon: LucideIcons.bookOpen,
              label: 'Synopsis',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTab(
    ColorScheme colors, {
    required AnimeDetailTab tab,
    required String label,
    IconData? icon,
  }) {
    final selected = selectedTab == tab;

    return Expanded(
      child: Material(
        color: selected ? colors.primaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: () => setState(() => selectedTab = tab),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(
                    icon,
                    size: 15,
                    color: selected
                        ? colors.onPrimaryContainer
                        : colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: 7),
                ],
                Text(
                  label,
                  style: TextStyle(
                    color: selected
                        ? colors.onPrimaryContainer
                        : colors.onSurfaceVariant,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTabContent(
    BuildContext context,
    ColorScheme colors,
    AnimeDetailModel detail,
  ) {
    switch (selectedTab) {
      case AnimeDetailTab.episodes:
        return _buildEpisodes(context, colors, detail);

      case AnimeDetailTab.synopsis:
        return _buildSynopsis(colors, detail);
    }
  }

  Widget _buildEpisodes(
    BuildContext context,
    ColorScheme colors,
    AnimeDetailModel detail,
  ) {
    final episodes = detail.episode.items;

    if (episodes.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 28),
          decoration: _panelDecoration(colors),
          child: Column(
            children: [
              Icon(
                LucideIcons.layers,
                size: 28,
                color: colors.onSurfaceVariant,
              ),
              const SizedBox(height: 10),
              Text(
                'No episodes available yet.',
                style: TextStyle(color: colors.onSurfaceVariant, fontSize: 13),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
      child: Container(
        decoration: _panelDecoration(colors),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
              child: Row(
                children: [
                  Icon(LucideIcons.layers, size: 17, color: colors.primary),
                  const SizedBox(width: 8),
                  Text(
                    'Episode List',
                    style: TextStyle(
                      color: colors.onSurface,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${episodes.length} episodes',
                    style: TextStyle(
                      color: colors.onSurfaceVariant,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            Divider(
              height: 1,
              indent: 12,
              endIndent: 12,
              color: colors.outlineVariant.withValues(alpha: 0.4),
            ),
            for (int index = 0; index < episodes.length; index++) ...[
              _buildEpisodeItem(
                context,
                colors,
                detail,
                episodes[index],
                index,
              ),
              if (index < episodes.length - 1)
                Divider(
                  height: 1,
                  indent: 12,
                  endIndent: 12,
                  color: colors.outlineVariant.withValues(alpha: 0.3),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildEpisodeItem(
    BuildContext context,
    ColorScheme colors,
    AnimeDetailModel detail,
    AnimeEpisodeModel episode,
    int index,
  ) {
    return InkWell(
      onTap: () => _playEpisode(detail, episode),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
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
                      color: colors.onSurface,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      height: 1.3,
                    ),
                  ),
                  Text(
                    // 'Episode ${index + 1}',
                    episode.id,
                    style: TextStyle(
                      color: colors.onSurfaceVariant,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Download',
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              padding: EdgeInsets.zero,
              onPressed: () {
                _downloadEpisode(context, detail, episode);
              },
              icon: Icon(
                LucideIcons.download,
                size: 17,
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSynopsis(ColorScheme colors, AnimeDetailModel detail) {
    final synopsis = detail.synopsis?.trim() ?? '';
    final hasSynopsis = synopsis.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: _panelDecoration(colors),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(LucideIcons.bookOpen, size: 17, color: colors.primary),
                const SizedBox(width: 8),
                Text(
                  'Synopsis',
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Divider(
              height: 1,
              color: colors.outlineVariant.withValues(alpha: 0.4),
            ),
            const SizedBox(height: 12),
            Text(
              hasSynopsis ? synopsis : 'No synopsis provided for this anime.',
              style: TextStyle(
                color: hasSynopsis ? colors.onSurface : colors.onSurfaceVariant,
                fontSize: 13,
                height: 1.7,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _playEpisode(AnimeDetailModel detail, AnimeEpisodeModel episode) {
    // The episode model has no id yet, so the list position identifies it.
    final index = detail.episode.items.indexOf(episode);

    context.push(
      '/anime/detail/${detail.source.name}/${detail.id}/watch/${episode.animeId}'
      '?index=${index < 0 ? 0 : index}',
      extra: detail,
    );
  }

  void _downloadEpisode(
    BuildContext context,
    AnimeDetailModel detail,
    AnimeEpisodeModel episode,
  ) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Download ${episode.title} belum diimplementasikan.'),
      ),
    );
  }
}
