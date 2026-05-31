import 'package:cached_network_image_ce/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:gap/gap.dart';
import 'package:kyounime/core/utils/capitalize.dart';
import 'package:kyounime/features/detail/state/episode_bloc.dart';
import 'package:kyounime_scraper/core/models/anime.dart';
import 'package:kyounime_scraper/core/models/anime_status.dart';
import 'package:kyounime_scraper/core/models/anime_type.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:go_router/go_router.dart';
import 'package:kyounime/core/constant/headers.dart';
import 'package:kyounime/core/services/locator.dart';
import 'package:kyounime/core/styles/colors.dart';
import 'package:kyounime/core/widgets/skeleton.dart';
import 'package:kyounime/features/detail/state/detail_bloc.dart';
import 'package:kyounime_scraper/core/models/anime_item.dart';
import 'package:kyounime_scraper/core/models/anime_source.dart';

part '../widgets/information_builder.dart';
part '../widgets/anime_image.dart';
part '../widgets/tag.dart';
part '../widgets/episode_card.dart';

class DetailScreen extends StatelessWidget {
  const DetailScreen({super.key, required this.item});

  final AnimeItem item;

  bool get isOtakudesu => item.source == AnimeSource.otakudesu;

  @override
  Widget build(BuildContext context) {
    final baseColor = adaptiveColor(
      context,
      dark: AppColors.darkBase,
      light: AppColors.lightBase,
    );

    final surfaceColor = adaptiveColor(
      context,
      dark: AppColors.darkSurface,
      light: AppColors.lightSurface,
    );
    return BlocProvider(
      create: (context) => locator<DetailBloc>()..add(FetchDetail(item: item)),
      child: Scaffold(
        body: SafeArea(
          child: Stack(
            children: [
              BlocBuilder<DetailBloc, DetailState>(
                builder: (context, state) {
                  if (state is DetailLoading) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (state is DetailLoaded) {
                    return BlocProvider(
                      create: (_) => locator<EpisodeBloc>()
                        ..add(
                          FetchEpisode(
                            url: state.anime.url,
                            source: state.anime.source,
                          ),
                        ),
                      child: CustomScrollView(
                        slivers: [
                          SliverToBoxAdapter(
                            child: SizedBox(
                              height: 280,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  ColorFiltered(
                                    colorFilter: ColorFilter.mode(
                                      AppColors.darkBase.withValues(alpha: 0.5),
                                      BlendMode.srcATop,
                                    ),
                                    child: AnimeImage(
                                      source: item.source,
                                      url: item.cover ?? item.poster,
                                    ),
                                  ),

                                  DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          Colors.transparent,
                                          surfaceColor.withValues(alpha: .1),
                                          baseColor,
                                        ],
                                        stops: const [0.2, 0.5, 1],
                                      ),
                                    ),
                                  ),

                                  Positioned(
                                    top: 0,
                                    left: 18,
                                    right: 18,
                                    child: SafeArea(
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          IconButton(
                                            onPressed: () => context.pop(),
                                            icon: const Icon(
                                              LucideIcons.chevronLeft,
                                            ),
                                          ),
                                          IconButton(
                                            onPressed: () {},
                                            icon: const Icon(
                                              LucideIcons.bookmark,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),

                                  Positioned(
                                    left: 18,
                                    right: 18,
                                    bottom: 0,
                                    child: Row(
                                      spacing: 9,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Hero(
                                          tag: item.poster,
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                            child: SizedBox(
                                              width: 130,
                                              child: AspectRatio(
                                                aspectRatio: 3 / 4,
                                                child: AnimeImage(
                                                  source: item.source,
                                                  url: item.poster,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.end,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            spacing: 9,
                                            children: [
                                              Text(
                                                item.title,
                                                maxLines: 3,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 24,
                                                  height: 1.2,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              Wrap(
                                                spacing: 9,
                                                runSpacing: 9,
                                                children: [
                                                  Tag(
                                                    text:
                                                        AnimeType.toTypeString(
                                                          state
                                                                  .anime
                                                                  .animeType ??
                                                              AnimeType.unknown,
                                                        ).toUpperCase(),
                                                  ),
                                                  Tag(
                                                    text:
                                                        AnimeStatus.toStatusString(
                                                          state.anime.status ??
                                                              AnimeStatus
                                                                  .unknown,
                                                        ).toUpperCase(),
                                                  ),
                                                  // Tag(
                                                  //   text:
                                                  //       state
                                                  //           .anime
                                                  //           .releaseDate
                                                  //           ?.year
                                                  //           .toString() ??
                                                  //       "unknown",
                                                  // ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          SliverPadding(
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            sliver: SliverList(
                              delegate: SliverChildListDelegate([
                                // sinopsis
                                Gap(18),
                                Text(
                                  "Synopsis",
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Gap(9),
                                Text(
                                  state.anime.synopsis ?? '-',
                                  style: TextStyle(
                                    color: adaptiveColor(
                                      context,
                                      dark: AppColors.darkText,
                                      light: AppColors.lightText,
                                    ).withValues(alpha: .8),
                                    height: 1.7,
                                    fontSize: 14,
                                  ),
                                ),

                                // info
                                Gap(18),
                                Text(
                                  "Information",
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Gap(9),
                                InformationBuilder(anime: state.anime),

                                // Episode
                                Gap(18),
                                Text(
                                  "Episode",
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Gap(9),
                                BlocBuilder<EpisodeBloc, EpisodeState>(
                                  builder: (context, state) {
                                    if (state is EpisodeLoaded) {
                                      return Column(
                                        children: List.generate(
                                          state.episode.items.length,
                                          (index) {
                                            final episode =
                                                state.episode.items[index];

                                            return Padding(
                                              padding: const EdgeInsets.only(
                                                bottom: 10,
                                              ),
                                              child: EpisodeCard(
                                                title: episode.title,
                                                number: index + 1,
                                                onTap: () {},
                                              ),
                                            );
                                          },
                                        ),
                                      );
                                    }
                                    return Text("No data");
                                  },
                                ),
                              ]),
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  if (state is DetailError) {
                    return Center(child: Text(state.message));
                  }

                  return const SizedBox.shrink();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
