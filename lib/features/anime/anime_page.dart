import 'dart:async';

import 'package:kyounime/features/anime/anime_controller.dart';
import 'package:kyounime/features/anime/widgets/anime_content_tile.dart';
import 'package:kyounime/features/anime/widgets/anime_featured_card.dart';
import 'package:kyounime/shared/theme/app_colors.dart';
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
  late final TextEditingController searchController;
  bool searchVisible = false;

  @override
  void initState() {
    super.initState();
    controller = AnimeController();
    searchController = TextEditingController();
    unawaited(controller.initialize());
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Anime'),
        actions: [
          IconButton(
            tooltip: searchVisible ? 'Close search' : 'Search anime',
            onPressed: () {
              setState(() => searchVisible = !searchVisible);
              if (!searchVisible) {
                searchController.clear();
                unawaited(controller.search(''));
              }
            },
            icon: Icon(searchVisible ? Icons.close : Icons.search),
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
                if (searchVisible) ...[
                  TextField(
                    controller: searchController,
                    autofocus: true,
                    textInputAction: TextInputAction.search,
                    onSubmitted: controller.search,
                    decoration: InputDecoration(
                      hintText: 'Search anime...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: IconButton(
                        tooltip: 'Search',
                        onPressed: () => controller.search(searchController.text),
                        icon: const Icon(Icons.arrow_forward_rounded),
                      ),
                      filled: true,
                      fillColor: AppColors.mantle,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
                _AnimeFilter(
                  selected: controller.filter.value,
                  onChanged: controller.selectFilter,
                ),
                const SizedBox(height: 22),
                _SourceFilter(
                  sources: controller.visibleSources,
                  selectedId: controller.selectedExtensionId.value,
                  onChanged: controller.selectSource,
                ),
                const SizedBox(height: 22),
                if (controller.isLoading.value && items.isNotEmpty)
                  const LinearProgressIndicator(minHeight: 2),
                if (controller.isLoading.value && items.isNotEmpty)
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
                  AnimeFeaturedCard(entry: featured)
                else if (controller.error.value != null)
                  _AnimeEmptyState(
                    icon: Icons.cloud_off_outlined,
                    title: 'Could not load anime',
                    message: controller.error.value.toString(),
                    actionLabel: 'Try again',
                    onAction: controller.loadContent,
                  )
                else if (extensions.isEmpty)
                  _AnimeEmptyState(
                    icon: Icons.extension_outlined,
                    title: 'No anime sources installed',
                    message:
                        'Install an extension that supports anime to discover its catalog.',
                    actionLabel: 'Refresh',
                    onAction: controller.refresh,
                  )
                else
                  const _AnimeEmptyState(
                    icon: Icons.movie_filter_outlined,
                    title: 'No anime found',
                    message:
                        'Try another source or switch the listing category.',
                  ),
                if (items.length > 1) ...[
                  const SizedBox(height: 24),
                  _SectionHeading(
                    title: controller.searchQuery.value.isNotEmpty
                        ? 'Search results'
                        : controller.filter.value == AnimeListingFilter.ongoing
                        ? 'Currently airing'
                        : 'Popular this week',
                    trailing: '${items.length - 1} titles',
                  ),
                  const SizedBox(height: 8),
                  for (final entry in items.skip(1))
                    AnimeContentTile(
                      key: ValueKey('${entry.extension.id}:${entry.content.id}'),
                      entry: entry,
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
      _FilterChip(
        label: 'All',
        selected: selected == AnimeListingFilter.all,
        onTap: () => onChanged(AnimeListingFilter.all),
      ),
      const SizedBox(width: 8),
      _FilterChip(
        label: 'Ongoing',
        selected: selected == AnimeListingFilter.ongoing,
        onTap: () => onChanged(AnimeListingFilter.ongoing),
      ),
    ],
  );
}

class _SourceFilter extends StatelessWidget {
  const _SourceFilter({
    required this.sources,
    required this.selectedId,
    required this.onChanged,
  });

  final List<rust.ExtensionInfo> sources;
  final String? selectedId;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeading(title: 'By Source', trailing: 'Installed'),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _FilterChip(
                label: 'All',
                selected: selectedId == null,
                onTap: () => onChanged(null),
              ),
              for (final source in sources) ...[
                const SizedBox(width: 8),
                _FilterChip(
                  label: source.name,
                  selected: selectedId == source.id,
                  onTap: () => onChanged(source.id),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? AppColors.mauve : AppColors.mantle,
    borderRadius: BorderRadius.circular(30),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(30),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: selected ? AppColors.crust : AppColors.subtext0,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    ),
  );
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, this.trailing});

  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Text(title, style: Theme.of(context).textTheme.titleMedium),
      const Spacer(),
      if (trailing != null)
        Text(
          trailing!,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: AppColors.overlay1,
          ),
        ),
    ],
  );
}

class _AnimeEmptyState extends StatelessWidget {
  const _AnimeEmptyState({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 38, horizontal: 18),
    child: Column(
      children: [
        Icon(icon, size: 36, color: AppColors.overlay1),
        const SizedBox(height: 14),
        Text(
          title,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 6),
        Text(
          message,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: AppColors.subtext0,
          ),
        ),
        if (actionLabel != null && onAction != null) ...[
          const SizedBox(height: 12),
          TextButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ],
    ),
  );
}
