import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:kyounime/features/extensions/shared/extension_image.dart';
import 'package:kyounime/features/player/player_page.dart';
import 'package:kyounime/shared/theme/app_colors.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

import 'content_details_controller.dart';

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
            return _FailurePanel(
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
                _DetailsHero(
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
                              _GenreChip(label: genre),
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
                      _OverviewSection(
                        description: details.description,
                        status: details.status,
                        genres: details.genres,
                        sourceName: extension?.name,
                        sourceUrl: details.url,
                        entryCount: details.episodes.length,
                        isManga: isManga,
                      ),
                      const SizedBox(height: 20),
                      _EpisodeSection(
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

class _DetailsAppBar extends StatelessWidget {
  const _DetailsAppBar({required this.onBack, required this.onBookmark});

  final VoidCallback onBack;
  final VoidCallback onBookmark;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: kToolbarHeight,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _RoundActionButton(
            icon: Icons.arrow_back_rounded,
            tooltip: 'Back',
            onPressed: onBack,
          ),
          _RoundActionButton(
            icon: Icons.bookmark_add_outlined,
            tooltip: 'Save to bookmarks',
            onPressed: onBookmark,
          ),
        ],
      ),
    ),
  );
}

class _RoundActionButton extends StatelessWidget {
  const _RoundActionButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: tooltip,
    child: SizedBox.square(
      dimension: 32,
      child: Material(
        color: AppColors.crust.withValues(alpha: 0.88),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: Center(child: Icon(icon, color: AppColors.text, size: 21)),
        ),
      ),
    ),
  );
}

class _DetailsHero extends StatelessWidget {
  const _DetailsHero({
    required this.extensionId,
    required this.poster,
    required this.banner,
    required this.title,
    required this.kindLabel,
    required this.status,
  });

  final String extensionId;
  final String? poster;
  final String? banner;
  final String title;
  final String kindLabel;
  final String? status;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 250,
    child: Stack(
      fit: StackFit.expand,
      children: [
        _BackdropImage(
          extensionId: extensionId,
          bannerUrl: banner,
          posterUrl: poster,
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: _DetailsAppBar(
            onBack: () => context.pop(),
            onBookmark: () {
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    content: Text('Bookmark saving is not available yet.'),
                  ),
                );
            },
          ),
        ),
        Positioned(
          left: 18,
          right: 18,
          bottom: 14,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _Poster(extensionId: extensionId, url: poster),
              const SizedBox(width: 16),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontSize: 21,
                          height: 1.2,
                          fontWeight: FontWeight.w700,
                          color: AppColors.text,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        kindLabel,
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              color: AppColors.lavender,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      if (status != null) ...[
                        const SizedBox(height: 8),
                        _StatusPill(status: status!),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _BackdropImage extends StatelessWidget {
  const _BackdropImage({
    required this.extensionId,
    required this.bannerUrl,
    required this.posterUrl,
  });

  final String extensionId;
  final String? bannerUrl;
  final String? posterUrl;

  @override
  Widget build(BuildContext context) {
    Widget image(String url) => ExtensionImage(
      extensionId: extensionId,
      url: url,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => const ColoredBox(color: AppColors.mantle),
    );

    Widget blurredPoster() => ImageFiltered(
      imageFilter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
      child: Transform.scale(scale: 1.18, child: image(posterUrl!)),
    );

    final Widget background;
    if (bannerUrl != null) {
      background = ExtensionImage(
        extensionId: extensionId,
        url: bannerUrl!,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => posterUrl == null
            ? const ColoredBox(color: AppColors.mantle)
            : blurredPoster(),
      );
    } else if (posterUrl != null) {
      background = blurredPoster();
    } else {
      background = const ColoredBox(color: AppColors.mantle);
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        background,
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                AppColors.crust.withValues(alpha: 0.18),
                AppColors.crust.withValues(alpha: 0.48),
                AppColors.crust,
              ],
              stops: const [0, 0.52, 1],
            ),
          ),
        ),
      ],
    );
  }
}

class _Poster extends StatelessWidget {
  const _Poster({required this.extensionId, required this.url});
  final String extensionId;
  final String? url;

  @override
  Widget build(BuildContext context) => Container(
    width: 112,
    height: 158,
    decoration: BoxDecoration(
      color: AppColors.surface0,
      borderRadius: BorderRadius.circular(14),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.28),
          blurRadius: 18,
          offset: const Offset(0, 8),
        ),
      ],
    ),
    clipBehavior: Clip.antiAlias,
    child: url == null
        ? const Icon(Icons.image_outlined, size: 36, color: AppColors.overlay1)
        : ExtensionImage(
            extensionId: extensionId,
            url: url!,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
          ),
  );
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.surface0,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      child: Text(
        status,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: AppColors.green),
      ),
    ),
  );
}

class _GenreChip extends StatelessWidget {
  const _GenreChip({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.mantle,
      border: Border.all(color: AppColors.surface0),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: AppColors.subtext1),
      ),
    ),
  );
}

class _OverviewSection extends StatelessWidget {
  const _OverviewSection({
    required this.description,
    required this.status,
    required this.genres,
    required this.sourceName,
    required this.sourceUrl,
    required this.entryCount,
    required this.isManga,
  });

  final String? description;
  final String? status;
  final List<String> genres;
  final String? sourceName;
  final String? sourceUrl;
  final int entryCount;
  final bool isManga;

  @override
  Widget build(BuildContext context) {
    final entryLabel = isManga ? 'Chapters' : 'Episodes';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Synopsis', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 9),
        _ExpandableSynopsis(description: description),

        const SizedBox(height: 22),
        Text('Information', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 10),
        _InfoRow(
          icon: Icons.category_outlined,
          label: 'Type',
          value: isManga ? 'Manga' : 'Anime',
        ),
        if (status != null)
          _InfoRow(icon: Icons.info_outline, label: 'Status', value: status!),
        _InfoRow(
          icon: Icons.list_alt_rounded,
          label: entryLabel,
          value: entryCount.toString(),
        ),
        if (sourceName != null)
          _InfoRow(
            icon: Icons.extension_outlined,
            label: 'Source',
            value: sourceName!,
          ),
        if (sourceUrl != null)
          _InfoRow(
            icon: Icons.language_rounded,
            label: 'Website',
            value: Uri.tryParse(sourceUrl!)?.host ?? sourceUrl!,
          ),
        if (genres.isNotEmpty)
          _InfoRow(
            icon: Icons.local_offer_outlined,
            label: 'Genres',
            value: genres.join(', '),
          ),
      ],
    );
  }
}

class _ExpandableSynopsis extends StatefulWidget {
  const _ExpandableSynopsis({required this.description});

  final String? description;

  @override
  State<_ExpandableSynopsis> createState() => _ExpandableSynopsisState();
}

class _ExpandableSynopsisState extends State<_ExpandableSynopsis> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final description = widget.description?.trim() ?? '';
    if (description.isEmpty) {
      return Text(
        'No description is available for this title.',
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(height: 1.55, color: AppColors.overlay1),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedSize(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeInOut,
          alignment: Alignment.topCenter,
          child: Text(
            description,
            maxLines: _expanded ? null : 4,
            overflow: _expanded ? TextOverflow.visible : TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(height: 1.55, color: AppColors.subtext1),
          ),
        ),
        if (description.length > 220)
          TextButton(
            onPressed: () => setState(() => _expanded = !_expanded),
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 36),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(_expanded ? 'Show less' : 'Read more'),
          ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.lavender),
        const SizedBox(width: 11),
        SizedBox(
          width: 76,
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
        Expanded(
          child: Text(value, style: Theme.of(context).textTheme.bodyMedium),
        ),
      ],
    ),
  );
}

class _EpisodeSection extends StatelessWidget {
  const _EpisodeSection({
    required this.extensionId,
    required this.controller,
    required this.episodes,
    required this.isManga,
    required this.onSelect,
  });

  final String extensionId;
  final ContentDetailsController controller;
  final List<rust.Episode> episodes;
  final bool isManga;
  final ValueChanged<rust.Episode> onSelect;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Text(
            isManga ? 'Chapters' : 'Episodes',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const Spacer(),
          Text(
            '${episodes.length} available',
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: AppColors.overlay1),
          ),
        ],
      ),
      const SizedBox(height: 10),
      if (episodes.isEmpty)
        const _EmptyPanel(
          message: 'This source has not provided any entries yet.',
        )
      else
        for (var index = 0; index < episodes.length; index++)
          _EpisodeTile(
            episode: episodes[index],
            index: index,
            isManga: isManga,
            controller: controller,
            onSelect: onSelect,
          ),
      SignalBuilder(
        builder: (context) {
          if (controller.selectedEpisode.value == null) {
            return const SizedBox.shrink();
          }
          return Padding(
            padding: const EdgeInsets.only(top: 20),
            child: _MediaSection(
              extensionId: extensionId,
              controller: controller,
              isManga: isManga,
            ),
          );
        },
      ),
    ],
  );
}

class _EpisodeTile extends StatelessWidget {
  const _EpisodeTile({
    required this.episode,
    required this.index,
    required this.isManga,
    required this.controller,
    required this.onSelect,
  });

  final rust.Episode episode;
  final int index;
  final bool isManga;
  final ContentDetailsController controller;
  final ValueChanged<rust.Episode> onSelect;

  @override
  Widget build(BuildContext context) => SignalBuilder(
    builder: (context) {
      final selected = controller.selectedEpisode.value?.id == episode.id;
      final title =
          episode.title ??
          (episode.number == null
              ? '${isManga ? 'Chapter' : 'Episode'} ${index + 1}'
              : '${isManga ? 'Chapter' : 'Episode'} ${episode.number}');
      return Padding(
        padding: const EdgeInsets.only(bottom: 7),
        child: Material(
          color: selected ? AppColors.surface0 : AppColors.mantle,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => onSelect(episode),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: selected ? AppColors.mauve : AppColors.surface0,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '${episode.number ?? index + 1}',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: selected ? AppColors.crust : AppColors.subtext1,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (episode.date != null) ...[
                          const SizedBox(height: 3),
                          Text(
                            episode.date!,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ],
                    ),
                  ),
                  Icon(
                    selected
                        ? Icons.keyboard_arrow_up_rounded
                        : (isManga
                              ? Icons.menu_book_outlined
                              : Icons.play_circle_outline),
                    color: selected ? AppColors.mauve : AppColors.overlay1,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _MediaSection extends StatelessWidget {
  const _MediaSection({
    required this.extensionId,
    required this.controller,
    required this.isManga,
  });

  final String extensionId;
  final ContentDetailsController controller;
  final bool isManga;

  @override
  Widget build(BuildContext context) => SignalBuilder(
    builder: (context) {
      if (!controller.supportsMedia) {
        return const _EmptyPanel(
          message: 'This extension does not provide media for entries.',
        );
      }
      if (controller.isLoadingSources.value) {
        return const Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        );
      }
      if (controller.sourceError.value != null) {
        return _FailurePanel(
          message: controller.sourceError.value.toString(),
          onRetry: () {
            final selected = controller.selectedEpisode.value;
            if (selected != null) unawaited(controller.selectEpisode(selected));
          },
        );
      }

      final sources = controller.mediaSources.value;
      if (sources.isEmpty) {
        return const _EmptyPanel(
          message: 'No media sources were returned for this entry.',
        );
      }

      if (isManga) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Chapter pages',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 10),
            for (var index = 0; index < sources.length; index++)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: ExtensionImage(
                    extensionId: extensionId,
                    url: sources[index].url,
                    headers: sources[index].headers,
                    fit: BoxFit.contain,
                    frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
                      if (wasSynchronouslyLoaded || frame != null) return child;
                      return Container(
                        height: 220,
                        color: AppColors.mantle,
                        alignment: Alignment.center,
                        child: const CircularProgressIndicator(),
                      );
                    },
                    loadingBuilder: (context, child, progress) {
                      if (progress == null) return child;
                      return Container(
                        height: 220,
                        color: AppColors.mantle,
                        alignment: Alignment.center,
                        child: const CircularProgressIndicator(),
                      );
                    },
                    errorBuilder: (_, _, _) => Container(
                      padding: const EdgeInsets.all(16),
                      color: AppColors.mantle,
                      child: Row(
                        children: [
                          const Icon(
                            Icons.broken_image_outlined,
                            color: AppColors.overlay1,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              sources[index].label ??
                                  'Unable to load page ${index + 1}.',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Available servers',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 10),
          for (final source in sources)
            _MediaSourceTile(controller: controller, source: source),
        ],
      );
    },
  );
}

class _MediaSourceTile extends StatelessWidget {
  const _MediaSourceTile({required this.controller, required this.source});
  final ContentDetailsController controller;
  final rust.MediaSource source;

  @override
  Widget build(BuildContext context) => SignalBuilder(
    builder: (context) {
      final isResolving = controller.resolvingSource.value == source;
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: AppColors.mantle,
          borderRadius: BorderRadius.circular(12),
          child: ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            leading: isResolving
                ? const SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(
                    Icons.play_circle_outline_rounded,
                    color: AppColors.lavender,
                  ),
            title: Text(source.label ?? 'Streaming server'),
            subtitle: Text(
              Uri.tryParse(source.url)?.host ?? source.url,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            enabled: controller.resolvingSource.value == null,
            onTap: () async {
              final resolved = await controller.resolveSource(source);
              if (!context.mounted) return;
              if (resolved == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      controller.resolveError.value?.toString() ??
                          'Unable to resolve this source.',
                    ),
                  ),
                );
                return;
              }

              final episode = controller.selectedEpisode.value;
              final details = controller.details.value;
              final episodeTitle =
                  episode?.title ??
                  (episode?.number == null
                      ? 'Episode'
                      : 'Episode ${episode!.number}');
              context.pushNamed(
                'player',
                extra: PlayerRouteArguments(
                  sourceUrl: resolved.url,
                  headers: resolved.headers,
                  contentTitle: details?.title ?? 'Now playing',
                  episodeTitle: episodeTitle,
                ),
              );
            },
          ),
        ),
      );
    },
  );
}

class _EmptyPanel extends StatelessWidget {
  const _EmptyPanel({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: AppColors.mantle,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.surface0),
    ),
    child: Text(
      message,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.bodySmall,
    ),
  );
}

class _FailurePanel extends StatelessWidget {
  const _FailurePanel({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Content details')),
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 38,
              color: AppColors.red,
            ),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 14),
            FilledButton.tonal(
              onPressed: onRetry,
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    ),
  );
}
