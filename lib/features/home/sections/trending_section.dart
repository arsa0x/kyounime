import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kyounime/app/routes/app_route_names.dart';
import 'package:kyounime_scraper/kyounime_anime.dart';
import 'package:kyounime/core/extensions/string.dart';
import 'package:kyounime/providers/anime_repository_provider.dart';
import 'package:kyounime/widgets/image_network.dart';
import 'package:kyounime/widgets/skeleton.dart';
import 'package:carousel_slider/carousel_slider.dart';

class TrendingSection extends ConsumerWidget {
  const TrendingSection({
    super.key,
    required this.colors,
    required this.selectedSource,
  });

  final AnimeSourceKind selectedSource;
  final ColorScheme colors;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final params = AnimeFetchParam(kind: selectedSource, page: 0);

    final asyncTrending = ref.watch(trendingAnimeProvider(params));

    return asyncTrending.when(
      loading: () => _buildLoading(),

      error: (error, stackTrace) => _buildError(context, ref, params, error),

      data: (data) {
        if (data.items.isEmpty) {
          return _buildEmpty();
        }

        return _buildCarousel(context, data.items);
      },
    );
  }

  Widget _buildCarousel(BuildContext context, List<AnimeSummaryModel> items) {
    return Container(
      height: 192,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: CarouselSlider(
        options: CarouselOptions(
          height: 192,
          autoPlay: true,
          viewportFraction: 1,
          enlargeCenterPage: false,
          enableInfiniteScroll: false,
          autoPlayAnimationDuration: const Duration(milliseconds: 1000),
        ),
        items: items.map((item) {
          return InkWell(
            onTap: () => context.pushNamed(
              AppRouteNames.animeDetail,
              pathParameters: {
                'source': item.source.name,
                'id': item.id,
              },
            ),
            child: Container(
              decoration: BoxDecoration(
                color: colors.surfaceContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ImageNetwork(item.banner ?? item.poster, source: item.source),

                  BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                    child: Container(
                      color: colors.surface.withValues(alpha: 0.55),
                    ),
                  ),

                  Row(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: AspectRatio(
                          aspectRatio: 2 / 3,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(7),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.45),
                                  blurRadius: 12,
                                  offset: const Offset(3, 4),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(7),
                              child: ImageNetwork(
                                item.poster,
                                source: item.source,
                              ),
                            ),
                          ),
                        ),
                      ),

                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(4, 16, 16, 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: colors.onSurface,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  height: 1.15,
                                ),
                              ),

                              const Spacer(),

                              Row(
                                spacing: 6,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: colors.primaryContainer,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      item.animeType?.name.toUpperCase() ??
                                          'UNKNOWN',
                                      style: TextStyle(
                                        color: colors.onPrimaryContainer,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    item.source.name.capitalize(),
                                    style: TextStyle(
                                      color: colors.onSurfaceVariant,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildLoading() {
    return Container(
      height: 192,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: skeleton(
        rounded: 8,
        color: colors.surfaceContainer,
        child: Center(child: CircularProgressIndicator()),
      ),
    );
  }

  Widget _buildError(
    BuildContext context,
    WidgetRef ref,
    AnimeFetchParam params,
    Object error,
  ) {
    return Container(
      height: 192,
      margin: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 32, color: colors.error),
            const SizedBox(height: 8),
            Text(
              'Failed to load trending anime',
              style: TextStyle(color: colors.onSurface),
            ),
            const SizedBox(height: 8),
            FilledButton.tonal(
              onPressed: () {
                ref.invalidate(trendingAnimeProvider(params));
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
      height: 192,
      margin: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Center(
        child: Text(
          'No trending anime',
          style: TextStyle(color: colors.onSurfaceVariant),
        ),
      ),
    );
  }
}
