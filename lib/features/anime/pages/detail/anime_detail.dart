import 'dart:ui';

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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 24,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildBackButton(),
              Padding(
                padding: const EdgeInsets.only(left: 4, top: 4),
                child: IconButton(
                  onPressed: () {},
                  icon: const Icon(LucideIcons.bookmarkOff),
                ),
              ),
            ],
          ),

          skeleton(
            width: double.infinity,
            height: 280,
            color: colors.surfaceContainer,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: 14,
              children: [
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: skeleton(
                    width: 140,
                    height: 210,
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
                          width: 100,
                          height: 22,
                          color: colors.surfaceContainerHighest,
                        ),
                        skeleton(
                          height: 26,
                          color: colors.surfaceContainerHighest,
                        ),
                        skeleton(
                          width: 180,
                          height: 18,
                          color: colors.surfaceContainerHighest,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Column(
              spacing: 10,
              children: [
                skeleton(
                  width: double.infinity,
                  height: 20,
                  color: colors.surfaceContainer,
                ),
                skeleton(
                  width: double.infinity,
                  height: 20,
                  color: colors.surfaceContainer,
                ),
                skeleton(
                  width: 240,
                  height: 20,
                  color: colors.surfaceContainer,
                ),
              ],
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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.circleAlert, size: 48, color: colors.error),
            const SizedBox(height: 16),
            Text(
              'Failed to load anime details',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colors.onSurface,
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Something went wrong while loading this anime.',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                OutlinedButton(
                  onPressed: () => context.pop(),
                  child: const Text('Back'),
                ),
                FilledButton(
                  onPressed: () {
                    ref.invalidate(detailAnimeProvider(_params));
                  },
                  child: const Text('Retry'),
                ),
              ],
            ),
          ],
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildBackButton(),
              Padding(
                padding: const EdgeInsets.only(right: 4, top: 4),
                child: IconButton(
                  onPressed: () {},
                  icon: const Icon(LucideIcons.bookmark),
                ),
              ),
            ],
          ),

          _buildHero(context, colors, detail),

          _buildInfo(context, colors, detail),

          _buildTabs(colors),

          _buildTabContent(context, colors, detail),
        ],
      ),
    );
  }

  Widget _buildBackButton() {
    return Padding(
      padding: const EdgeInsets.only(left: 4, top: 4),
      child: IconButton(
        onPressed: () => context.pop(),
        icon: const Icon(LucideIcons.chevronLeft),
      ),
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
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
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

          BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 3, sigmaY: 3),
            child: Container(color: colors.surface.withValues(alpha: 0.35)),
          ),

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
    return Padding(
      padding: EdgeInsets.only(top: 12, left: 12, right: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          _textInfo("Title", detail.title),
          _textInfo("Type", detail.type.name.toUpperCase()),
          _textInfo("Source", detail.source.name.capitalize()),
          _textInfo("Status", detail.status.name),
          _textInfo("Total episode", "${detail.totalEpisode ?? "Unknown"}"),
          _textInfo(
            "Genre",
            detail.genres.map((genre) => genre.name).join(", "),
          ),
        ],
      ),
    );
  }

  Widget _textInfo(String label, String value) => Text.rich(
    TextSpan(
      text: '$label: ',
      style: const TextStyle(fontWeight: FontWeight.bold),
      children: <InlineSpan>[
        TextSpan(
          text: value,
          style: const TextStyle(fontWeight: FontWeight.normal),
        ),
      ],
    ),
  );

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
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          _buildTab(
            colors,
            tab: AnimeDetailTab.episodes,
            icon: LucideIcons.layers,
            label: 'Episodes',
          ),

          _buildTab(colors, tab: AnimeDetailTab.synopsis, label: 'Synopsis'),
        ],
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
      child: InkWell(
        onTap: () {
          setState(() {
            selectedTab = tab;
          });
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: selected ? colors.primary : colors.outlineVariant,
                width: selected ? 2 : 1,
              ),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 6,
            children: [
              if (icon != null)
                Icon(
                  icon,
                  size: 16,
                  color: selected ? colors.primary : colors.onSurfaceVariant,
                ),

              Text(
                label,
                style: TextStyle(
                  color: selected ? colors.primary : colors.onSurfaceVariant,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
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
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 40),
        child: Center(
          child: Text(
            'No episodes available yet.',
            style: TextStyle(color: colors.onSurfaceVariant),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 30),
      child: Column(
        spacing: 8,
        children: [
          for (int index = 0; index < episodes.length; index++)
            _buildEpisodeItem(context, colors, detail, episodes[index], index),
        ],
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
    return Material(
      color: colors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: () => _playEpisode(detail, episode),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(LucideIcons.play, size: 17, color: colors.primary),
              ),

              const SizedBox(width: 11),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 3,
                  children: [
                    Text(
                      episode.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.onSurface,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),

                    Text(
                      'Episode ${index + 1}',
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),

              IconButton(
                tooltip: 'Download',
                onPressed: () {
                  _downloadEpisode(context, detail, episode);
                },
                icon: Icon(
                  LucideIcons.download,
                  size: 18,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSynopsis(ColorScheme colors, AnimeDetailModel detail) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 30),
      child: Text(
        detail.synopsis?.trim().isNotEmpty == true
            ? detail.synopsis!.trim()
            : 'No synopsis provided for this anime.',
        style: TextStyle(color: colors.onSurface, fontSize: 14, height: 1.6),
      ),
    );
  }

  void _playEpisode(AnimeDetailModel detail, AnimeEpisodeModel episode) {}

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
