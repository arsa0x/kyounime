import 'package:go_router/go_router.dart';
import 'package:kyounime/features/content/controllers/section_controller.dart';
import 'package:kyounime/features/content/widgets/source_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

import 'package:kyounime/shared/widgets/extension_image.dart';
import 'package:kyounime/shared/theme/app_colors.dart';
import 'package:kyounime/shared/widgets/compact_card.dart';
import 'package:kyounime/shared/widgets/skeleton.dart';
import 'package:kyounime/shared/widgets/content_page_components.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;

class CarouselSection extends StatelessWidget {
  const CarouselSection({super.key, required this.controller});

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

              // Keep the loading state visible when switching sources too.
              if (loading)
                SizedBox(
                  height: 260,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    scrollDirection: Axis.horizontal,
                    itemCount: 4,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (context, _) => SizedBox(
                      width: MediaQuery.sizeOf(context).width - 24,
                      child: const FeaturedCardSkeleton(),
                    ),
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
                _FeaturedCarousel(
                  children: [
                    for (var index = 0; index < items.length; index++)
                      _FeaturedCard(
                        title: items[index].content.title,
                        extensionId: items[index].extension.id,
                        imageUrl:
                            items[index].content.banner ??
                            items[index].content.poster,
                        section: label,
                        index: index + 1,
                        sourceName: items[index].extension.id,
                        onTap: () {
                          final entry = items[index];
                          final extensionId = entry.extension.id;

                          context.pushNamed(
                            'content-details',
                            pathParameters: {
                              'extensionId': extensionId,
                              'contentId': entry.content.id,
                            },
                            queryParameters: {
                              'kind': rust.ContentKind.anime.name,
                            },
                          );
                        },
                      ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }
}


/// Loading placeholder that mirrors the featured carousel card dimensions.
class FeaturedCardSkeleton extends StatelessWidget {
  const FeaturedCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 260,
      decoration: BoxDecoration(
        color: AppColors.surface0,
        border: Border.all(color: AppColors.surface1, width: 1),
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Align(
              alignment: Alignment.topLeft,
              child: skeleton(
                width: 112,
                height: 26,
                rounded: 6,
                color: AppColors.surface2,
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                skeleton(
                  width: 72,
                  height: 10,
                  rounded: 4,
                  color: AppColors.surface2,
                ),
                const SizedBox(height: 8),
                FractionallySizedBox(
                  widthFactor: 0.82,
                  alignment: Alignment.centerLeft,
                  child: skeleton(
                    height: 22,
                    rounded: 5,
                    color: AppColors.surface2,
                  ),
                ),
                const SizedBox(height: 6),
                FractionallySizedBox(
                  widthFactor: 0.58,
                  alignment: Alignment.centerLeft,
                  child: skeleton(
                    height: 22,
                    rounded: 5,
                    color: AppColors.surface2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FeaturedCarousel extends StatefulWidget {
  const _FeaturedCarousel({required this.children});

  final List<Widget> children;

  @override
  State<_FeaturedCarousel> createState() => _FeaturedCarouselState();
}

class _FeaturedCarouselState extends State<_FeaturedCarousel> {
  late final PageController _controller;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _controller = PageController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 260,
          child: PageView.builder(
            controller: _controller,
            itemCount: widget.children.length,
            onPageChanged: (index) {
              setState(() => _currentPage = index);
            },
            itemBuilder: (context, index) {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: widget.children[index],
              );
            },
          ),
        ),

        const SizedBox(height: 14),

        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var index = 0; index < widget.children.length; index++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOut,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: index == _currentPage ? 22 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: index == _currentPage
                      ? AppColors.mauve
                      : AppColors.surface2,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _FeaturedCard extends StatelessWidget {
  const _FeaturedCard({
    required this.title,
    required this.extensionId,
    required this.imageUrl,
    required this.section,
    required this.index,
    required this.sourceName,
    required this.onTap,
  });

  final String title;
  final String extensionId;
  final String? imageUrl;
  final String section;
  final int index;
  final String sourceName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface0,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Background image
            if (imageUrl != null && imageUrl!.isNotEmpty)
              ExtensionImage(
                extensionId: extensionId,
                url: imageUrl!,
                fit: BoxFit.cover,
              )
            else
              const Center(
                child: Icon(
                  Icons.image_not_supported_outlined,
                  size: 36,
                  color: AppColors.subtext0,
                ),
              ),

            // Image overlay
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x33000000),
                    Color(0x00000000),
                    Color(0xE6000000),
                  ],
                  stops: [0, 0.35, 1],
                ),
              ),
            ),

            // Content
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top badges
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _FeaturedBadge(
                        icon: section == 'trending'
                            ? Icons.trending_up_rounded
                            : Icons.upcoming_outlined,
                        label:
                            '${section.toUpperCase()} #${index.toString().padLeft(2, '0')}',
                      ),
                      const Icon(
                        Icons.arrow_outward_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ],
                  ),

                  const Spacer(),

                  // Source
                  Text(
                    sourceName.toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                    ),
                  ),

                  const SizedBox(height: 6),

                  // Title
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      height: 1.15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeaturedBadge extends StatelessWidget {
  const _FeaturedBadge({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0x99000000),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.white24, width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: Colors.white),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 9,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }
}
