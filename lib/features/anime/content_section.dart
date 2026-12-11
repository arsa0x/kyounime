import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

import 'package:kyounime/features/anime/section_controller.dart';
import 'package:kyounime/shared/widgets/compact_card.dart';
import 'package:kyounime/shared/widgets/content_page_components.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;

class ContentSection extends StatelessWidget {
  const ContentSection({super.key, required this.controller});

  final AnimeSectionController controller;

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final items = controller.items.value;
        final sources = controller.sources.value;
        final selectedSourceId = controller.selectedSourceId.value;
        final loading = controller.isLoading.value;
        final error = controller.error.value;
        final label = controller.type.name;

        return Material(
          color: Colors.transparent,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  '${label[0].toUpperCase()}${label.substring(1)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                  ),
                ),
              ),

              if (sources.isNotEmpty)
                SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: sources.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemBuilder: (context, index) {
                      final source = sources[index];

                      return ContentFilterChip(
                        label: source.name.trim(),
                        selected: selectedSourceId == source.id,
                        onTap: () => controller.selectSource(source.id),
                      );
                    },
                  ),
                ),

              // Keep the loading state visible when switching sources too.
              if (loading)
                SizedBox(
                  height: 186,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    scrollDirection: Axis.horizontal,
                    itemCount: 4,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (_, _) => const CompactCardSkeleton(),
                  ),
                )
              else if (sources.isEmpty)
                const ContentEmptyState(
                  icon: Icons.extension_off_outlined,
                  title: 'No supported extensions',
                  message:
                      'Install an anime extension that supports this section '
                      'to see its content here.',
                )
              else if (error != null)
                ContentEmptyState(
                  icon: Icons.cloud_off_outlined,
                  title: 'Unable to load content',
                  message:
                      'Something went wrong while loading $label anime. '
                      'Check your connection and try again.',
                  actionLabel: 'Try again',
                  onAction: controller.refresh,
                )
              else if (items.isEmpty)
                ContentEmptyState(
                  icon: Icons.movie_filter_outlined,
                  title: 'No content available',
                  message:
                      'This source does not have any $label anime to show '
                      'right now.',
                  actionLabel: 'Retry',
                  onAction: controller.refresh,
                )
              else
                SizedBox(
                  height: 186,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    scrollDirection: Axis.horizontal,
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      final entry = items[index];
                      return CompactCard(
                        entry.content,
                        onTap: () => context.pushNamed(
                          'content-details',
                          pathParameters: {
                            'extensionId': entry.extension.id,
                            'contentId': entry.content.id,
                          },
                          queryParameters: {
                            'kind': rust.ContentKind.anime.name,
                          },
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
