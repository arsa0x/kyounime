import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

import 'package:kyounime/features/content/controllers/section_controller.dart';
import 'package:kyounime/shared/theme/app_colors.dart';
import 'package:kyounime/shared/widgets/compact_card.dart';
import 'package:kyounime/shared/widgets/content_page_components.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;

class ContentSection extends StatelessWidget {
  const ContentSection({super.key, required this.controller});

  final SectionController controller;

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
                  height: 38,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: sources.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemBuilder: (context, index) {
                      final source = sources[index];
                      final selected = selectedSourceId == source.id;
                      final name = source.name.trim();
                      final initial = name.isEmpty
                          ? '?'
                          : name.substring(0, 1).toUpperCase();

                      return _SourceChip(
                        label: name,
                        initial: initial,
                        selected: selected,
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
                      final extensionId = entry.extension.id;
                      return CompactCard(
                        content: entry.content,
                        extensionId: extensionId,
                        onTap: () => context.pushNamed(
                          'content-details',
                          pathParameters: {
                            'extensionId': extensionId,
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

class _SourceChip extends StatelessWidget {
  const _SourceChip({
    required this.label,
    required this.initial,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String initial;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AppColors.mauve.withValues(alpha: 0.12)
          : AppColors.mantle,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AppColors.mauve : AppColors.surface0,
              width: selected ? 1.2 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? AppColors.mauve : AppColors.surface0,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  initial,
                  style: TextStyle(
                    color: selected ? AppColors.crust : AppColors.subtext1,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: selected ? AppColors.text : AppColors.subtext1,
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
              if (selected) ...[
                const SizedBox(width: 4),
                const Icon(
                  Icons.check_circle,
                  size: 13,
                  color: AppColors.mauve,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
