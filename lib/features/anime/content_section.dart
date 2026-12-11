import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:signals/signals_flutter.dart';

import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:kyounime/features/anime/section_controller.dart';
import 'package:kyounime/shared/widgets/compact_card.dart';
import 'package:kyounime/shared/widgets/content_page_components.dart';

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
              // Section title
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

              // Source filters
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
                        onTap: () {
                          controller.selectSource(source.id);
                        },
                      );
                    },
                  ),
                ),

              // Section content
              if (loading && items.isEmpty)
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
              else if (error != null && items.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Center(
                    child: Column(
                      children: [
                        Text(error.toString()),
                        TextButton(
                          onPressed: controller.refresh,
                          child: const Text('Try again'),
                        ),
                      ],
                    ),
                  ),
                )
              else if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Center(child: Text('No $label anime found.')),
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
