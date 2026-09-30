import 'package:gap/gap.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kyounime/features/home/widgets/anime_source_button.dart';
import 'package:kyounime/features/home/widgets/section_header.dart';
import 'package:kyounime/providers/anime_repository_provider.dart';
import 'package:kyounime/providers/anime_source_provider.dart';
import 'package:kyounime/storage/preferences/anime_source_preference.dart';
import 'package:kyounime/widgets/compact_card.dart';

class CompleteSection extends ConsumerWidget {
  const CompleteSection({super.key, required this.colors});

  final ColorScheme colors;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const category = HomeSectionCategory.complete;

    final repository = ref.watch(animeRepositoryProvider);
    final sources = repository.getComlpeteSources();

    final sourceState = ref.watch(animeSourceStateProvider);
    final selectedSource = sourceState[category] ?? sources.first;

    final param = AnimeFetchParam(kind: selectedSource, page: 0);

    final asyncComplete = ref.watch(completeAnimeProvider(param));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        sectionHeader('Complete Anime'),

        animeSourceButtons(
          ref,
          category: category,
          sources: sources,
          selectedSource: selectedSource,
        ),

        asyncComplete.when(
          loading: () => _buildLoading(),

          error: (error, stackTrace) => _buildError(ref, param),

          data: (data) {
            if (data.items.isEmpty) {
              return _buildEmpty();
            }

            return _buildList(data.items);
          },
        ),
      ],
    );
  }

  Widget _buildList(List items) {
    return SizedBox(
      height: 186,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        separatorBuilder: (_, _) => const Gap(9),
        itemBuilder: (context, index) {
          return CompactCard(items[index]);
        },
        itemCount: items.length,
      ),
    );
  }

  Widget _buildLoading() {
    return SizedBox(
      height: 186,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        separatorBuilder: (_, _) => const Gap(9),
        itemBuilder: (_, _) {
          return const CompactCardSkeleton();
        },
        itemCount: 6,
      ),
    );
  }

  Widget _buildError(WidgetRef ref, AnimeFetchParam param) {
    return Container(
      height: 186,
      margin: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_outlined,
              size: 32,
              color: colors.onSurfaceVariant,
            ),

            const Gap(8),

            Text(
              'Failed to load complete anime',
              style: TextStyle(
                color: colors.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),

            const Gap(8),

            FilledButton.tonal(
              onPressed: () {
                ref.invalidate(completeAnimeProvider(param));
              },
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmpty() {
    return Container(
      height: 186,
      margin: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Center(
        child: Text(
          'No complete anime found',
          style: TextStyle(color: colors.onSurfaceVariant),
        ),
      ),
    );
  }
}
