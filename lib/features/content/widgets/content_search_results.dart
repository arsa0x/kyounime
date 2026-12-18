import 'package:kyounime/core/extensions/content_failure.dart';
import 'package:kyounime/features/content/controllers/content_search_controller.dart';
import 'package:kyounime/features/content/models/section_entry.dart';
import 'package:kyounime/shared/widgets/compact_card.dart';
import 'package:kyounime/shared/widgets/content_page_components.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

typedef SearchResultTap = void Function(
  BuildContext context,
  SectionEntry entry,
);

/// Displays the active search request and its result set.
class ContentSearchResults extends StatelessWidget {
  const ContentSearchResults({
    super.key,
    required this.controller,
    required this.onResultTap,
  });

  final ContentSearchController controller;
  final SearchResultTap onResultTap;

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        if (!controller.isSearchActive.value) {
          return const SizedBox.shrink();
        }

        final results = controller.results.value;
        final source = controller.selectedSource;
        final query = controller.selectedGenreId.value == null
            ? controller.query.value.trim()
            : controller.genres.value
                .where((genre) => genre.id == controller.selectedGenreId.value)
                .firstOrNull
                ?.name;

        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                query == null || query.isEmpty
                    ? 'Search results'
                    : 'Results for "$query"',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (source != null) ...[
                const SizedBox(height: 4),
                Text(
                  'From ${source.name}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              if (controller.isLoading.value && results.isEmpty)
                _SearchResultsLoading()
              else if (results.isEmpty && controller.error.value != null)
                ContentEmptyState(
                  icon: Icons.cloud_off_outlined,
                  title: 'Search failed',
                  message: controller.error.value is ContentFailure
                      ? (controller.error.value! as ContentFailure).message
                      : 'Unable to search this source.',
                  actionLabel:
                      controller.error.value is ContentFailure &&
                          !(controller.error.value! as ContentFailure).retryable
                      ? null
                      : 'Try again',
                  onAction:
                      controller.error.value is ContentFailure &&
                          !(controller.error.value! as ContentFailure).retryable
                      ? null
                      : controller.submit,
                )
              else if (results.isEmpty)
                const ContentEmptyState(
                  icon: Icons.search_off_rounded,
                  title: 'No results found',
                  message:
                      'Try another keyword or choose a different source.',
                )
              else ...[
                LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = (constraints.maxWidth / 142)
                        .floor()
                        .clamp(2, 6)
                        .toInt();
                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: results.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 10,
                        childAspectRatio: 130 / 190,
                      ),
                      itemBuilder: (context, index) {
                        final entry = results[index];
                        return CompactCard(
                          content: entry.content,
                          extensionId: entry.extension.id,
                          onTap: () => onResultTap(context, entry),
                        );
                      },
                    );
                  },
                ),
                if (controller.hasNext.value ||
                    controller.isLoadingMore.value ||
                    controller.error.value != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Column(
                      children: [
                        if (controller.error.value != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              'Could not load the next page. Your current results are still available.',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                            ),
                          ),
                        OutlinedButton.icon(
                          onPressed: controller.isLoadingMore.value ||
                                  (controller.error.value is ContentFailure &&
                                      !(controller.error.value! as ContentFailure).retryable)
                              ? null
                              : controller.loadMore,
                          icon: controller.isLoadingMore.value
                              ? const SizedBox.square(
                                  dimension: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Icon(
                                  controller.error.value == null
                                      ? Icons.expand_more
                                      : Icons.refresh,
                                ),
                          label: Text(
                            controller.isLoadingMore.value
                                ? 'Loading...'
                                : controller.error.value == null
                                ? 'Load more'
                                : 'Retry',
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _SearchResultsLoading extends StatelessWidget {
  const _SearchResultsLoading();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = (constraints.maxWidth / 142).floor().clamp(2, 6).toInt();
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: columns * 2,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: 12,
            crossAxisSpacing: 10,
            childAspectRatio: 130 / 190,
          ),
          itemBuilder: (context, index) => const CompactCardSkeleton(),
        );
      },
    );
  }
}
