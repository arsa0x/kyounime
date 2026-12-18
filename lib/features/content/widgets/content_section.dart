import 'package:go_router/go_router.dart';
import 'package:kyounime/core/extensions/content_failure.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

import 'package:kyounime/features/content/controllers/section_controller.dart';
import 'package:kyounime/features/content/widgets/source_selector.dart';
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
                SourceSelector(
                  sources: sources,
                  selectedSourceId: selectedSourceId,
                  onSelect: controller.selectSource,
                ),

              if (!loading &&
                  items.isNotEmpty &&
                  controller.sourceFailures.value.isNotEmpty)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: controller.sourceFailures.value.any(
                      (failure) => failure.retryable,
                    )
                        ? controller.refresh
                        : null,
                    icon: const Icon(Icons.warning_amber_rounded),
                    label: const Text('Some sources could not be loaded'),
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
                  message: error is ContentFailure
                      ? error.message
                      : 'Something went wrong while loading $label content.',
                  actionLabel: error is ContentFailure && !error.retryable
                      ? null
                      : 'Try again',
                  onAction: error is ContentFailure && !error.retryable
                      ? null
                      : controller.refresh,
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
