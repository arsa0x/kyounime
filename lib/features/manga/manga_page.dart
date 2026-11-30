import 'dart:async';

import 'package:kyounime/features/manga/manga_controller.dart';
import 'package:kyounime/shared/widgets/content_featured_card.dart';
import 'package:kyounime/shared/widgets/content_page_components.dart';
import 'package:kyounime/shared/widgets/content_tile.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

class MangaPage extends StatefulWidget {
  const MangaPage({super.key});

  @override
  State<MangaPage> createState() => _MangaPageState();
}

class _MangaPageState extends State<MangaPage> {
  late final MangaController controller;

  @override
  void initState() {
    super.initState();
    controller = MangaController();
    unawaited(controller.initialize());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Manga')),
      body: SignalBuilder(
        builder: (context) {
          final items = controller.items.value;
          final sources = controller.mangaExtensions;
          final isInitialLoading =
              controller.isLoading.value && sources.isEmpty;

          if (isInitialLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          return RefreshIndicator(
            onRefresh: controller.refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
              children: [
                _MangaFilter(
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
                    contentKind: rust.ContentKind.manga,
                  )
                else if (controller.error.value != null)
                  ContentEmptyState(
                    icon: Icons.cloud_off_outlined,
                    title: 'Could not load manga',
                    message: controller.error.value.toString(),
                    actionLabel: 'Try again',
                    onAction: controller.loadContent,
                  )
                else if (sources.isEmpty)
                  ContentEmptyState(
                    icon: Icons.extension_outlined,
                    title: 'No manga sources installed',
                    message: 'Install an extension that supports manga to discover its catalog.',
                    actionLabel: 'Refresh',
                    onAction: controller.refresh,
                  )
                else
                  const ContentEmptyState(
                    icon: Icons.menu_book_outlined,
                    title: 'No manga found',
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
                    title: controller.filter.value == MangaListingFilter.ongoing
                        ? 'Ongoing manga'
                        : 'Popular manga',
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
                      contentKind: rust.ContentKind.manga,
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

class _MangaFilter extends StatelessWidget {
  const _MangaFilter({required this.selected, required this.onChanged});

  final MangaListingFilter selected;
  final ValueChanged<MangaListingFilter> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      ContentFilterChip(
        label: 'All',
        selected: selected == MangaListingFilter.all,
        onTap: () => onChanged(MangaListingFilter.all),
      ),
      const SizedBox(width: 8),
      ContentFilterChip(
        label: 'Ongoing',
        selected: selected == MangaListingFilter.ongoing,
        onTap: () => onChanged(MangaListingFilter.ongoing),
      ),
    ],
  );
}
