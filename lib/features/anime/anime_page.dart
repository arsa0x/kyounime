import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:kyounime/features/anime/anime_controller.dart';
import 'package:kyounime/shared/widgets/content_tile.dart';
import 'package:kyounime/shared/widgets/content_featured_card.dart';
import 'package:kyounime/shared/widgets/content_page_components.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

class AnimePage extends StatefulWidget {
  const AnimePage({super.key});

  @override
  State<AnimePage> createState() => _AnimePageState();
}

class _AnimePageState extends State<AnimePage> {
  late final AnimeController controller;

  @override
  void initState() {
    super.initState();
    controller = AnimeController();
    unawaited(controller.initialize());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Anime'),
        actions: [
          IconButton(
            tooltip: 'Search anime',
            onPressed: () => context.pushNamed('anime-search'),
            icon: const Icon(Icons.search),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SignalBuilder(
        builder: (context) {
          final items = controller.items.value;
          final extensions = controller.animeExtensions;
          final isInitialLoading =
              controller.isLoading.value && extensions.isEmpty;

          if (isInitialLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          return RefreshIndicator(
            onRefresh: controller.refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
              children: [
                _AnimeFilter(
                  selected: controller.filter.value,
                  onChanged: controller.selectFilter,
                ),
                const SizedBox(height: 12),
                if (controller.isLoading.value && items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 44),
                    child: Center(
                      child: SizedBox.square(
                        dimension: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  )
                else if (controller.featured case final featured?)
                  ContentFeaturedCard(
                    content: featured.content,
                    sourceName: featured.extension.name,
                    extensionId: featured.extension.id,
                    contentKind: rust.ContentKind.anime,
                  )
                else if (controller.error.value != null)
                  ContentEmptyState(
                    icon: Icons.cloud_off_outlined,
                    title: 'Could not load anime',
                    message: controller.error.value.toString(),
                    actionLabel: 'Try again',
                    onAction: controller.loadContent,
                  )
                else if (extensions.isEmpty)
                  ContentEmptyState(
                    icon: Icons.extension_outlined,
                    title: 'No anime sources installed',
                    message: 'Install an extension that supports anime to discover its catalog.',
                    actionLabel: 'Refresh',
                    onAction: controller.refresh,
                  )
                else
                  const ContentEmptyState(
                    icon: Icons.movie_filter_outlined,
                    title: 'No anime found',
                    message:
                        'Try another source or switch the listing category.',
                  ),
                const SizedBox(height: 12),
                ContentSourceSelector(
                  sources: controller.visibleSources,
                  selectedId: controller.selectedExtensionId.value,
                  onChanged: controller.selectSource,
                ),
                if (items.length > 1) ...[
                  const SizedBox(height: 12),
                  ContentSectionHeading(
                    title: controller.searchQuery.value.isNotEmpty
                        ? 'Search results'
                        : controller.filter.value == AnimeListingFilter.ongoing
                        ? 'Currently airing'
                        : 'Popular this week',
                    trailing: '${items.length - 1} titles',
                  ),
                  const SizedBox(height: 8),
                  for (final entry in items.skip(1))
                    ContentTile(
                      key: ValueKey(
                        '${entry.extension.id}:${entry.content.id}',
                      ),
                      content: entry.content,
                      extensionId: entry.extension.id,
                      extensionName: entry.extension.name,
                      contentKind: rust.ContentKind.anime,
                    ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _AnimeFilter extends StatelessWidget {
  const _AnimeFilter({required this.selected, required this.onChanged});

  final AnimeListingFilter selected;
  final ValueChanged<AnimeListingFilter> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      ContentFilterChip(
        label: 'All',
        selected: selected == AnimeListingFilter.all,
        onTap: () => onChanged(AnimeListingFilter.all),
      ),
      const SizedBox(width: 8),
      ContentFilterChip(
        label: 'Ongoing',
        selected: selected == AnimeListingFilter.ongoing,
        onTap: () => onChanged(AnimeListingFilter.ongoing),
      ),
    ],
  );
}
