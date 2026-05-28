import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import 'package:kyounime/core/services/locator.dart';
import 'package:kyounime/core/widgets/layout.dart';
import 'package:kyounime/core/widgets/skeleton.dart';
import 'package:kyounime/features/home/state/batch_bloc.dart';
import 'package:kyounime/features/home/state/carousel_cubit.dart';
import 'package:kyounime/core/widgets/anime_card.dart';
import 'package:kyounime/features/home/state/ongoing_bloc.dart';
import 'package:kyounime/features/home/state/trending_bloc.dart';
import 'package:kyounime_scraper/core/models/anime_item.dart';
import 'package:carousel_slider/carousel_slider.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:kyounime/core/styles/colors.dart';

part '../widgets/home_carousel.dart';
part '../widgets/carousel.dart';
part '../widgets/carousel_indicator.dart';
part '../widgets/home_section.dart';
part '../widgets/home_header.dart';
part "../widgets/continue_watching_card.dart";

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => locator<OngoingBloc>()..add(FetchOngoing()),
        ),
        BlocProvider(create: (_) => locator<BatchBloc>()..add(FetchBatch())),
        BlocProvider(
          create: (_) => TrendingBloc(locator())..add(FetchTrending()),
        ),
      ],
      child: Layout(
        withPadding: false,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Stack(
                children: [
                  BlocProvider(
                    create: (_) => CarouselCubit(),
                    child: BlocBuilder<TrendingBloc, TrendingState>(
                      builder: (context, state) {
                        if (state is TrendingLoding) {
                          return HomeCarousel.skeleton();
                        }
                        if (state is TrendingError) {
                          return Text(state.message);
                        }
                        if (state is TrendingLoaded) {
                          return HomeCarousel(items: state.animeList);
                        }
                        return Text("no data");
                      },
                    ),
                  ),
                  // Positioned(
                  //   top: 0,
                  //   left: 0,
                  //   right: 0,
                  //   child: Container(
                  //     height: 120,
                  //     decoration: const BoxDecoration(
                  //       gradient: LinearGradient(
                  //         begin: Alignment.topCenter,
                  //         end: Alignment.bottomCenter,
                  //         colors: [AppColors.darkBase, Colors.transparent],
                  //       ),
                  //     ),
                  //   ),
                  // ),
                  // HomeHeader(),
                ],
              ),
            ),
            SliverToBoxAdapter(
              child: HomeSection(
                title: "New Release",
                description: "Fresh episodes this week",
                icon: Icon(LucideIcons.arrowRight),
                child: SizedBox(
                  height: AnimeCard.height,
                  child: BlocBuilder<OngoingBloc, OngoingState>(
                    builder: (context, state) {
                      if (state is OngoingLoding) {
                        return ListView.separated(
                          padding: EdgeInsets.symmetric(horizontal: 18),
                          scrollDirection: Axis.horizontal,
                          itemBuilder: (_, i) => AnimeCard.skeleton(),
                          separatorBuilder: (_, _) => const Gap(9),
                          itemCount: 6,
                        );
                      }
                      if (state is OngoingLoaded) {
                        return ListView.separated(
                          padding: EdgeInsets.symmetric(horizontal: 18),
                          scrollDirection: Axis.horizontal,
                          itemBuilder: (_, i) =>
                              AnimeCard(item: state.animeList[i]),
                          separatorBuilder: (_, _) => const Gap(9),
                          itemCount: state.animeList.length,
                        );
                      }
                      if (state is OngoingError) {
                        return Text(state.message);
                      }
                      return Text("no data");
                    },
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: HomeSection(
                title: "New Batch",
                description: "Fresh batch anime this year",
                icon: Icon(LucideIcons.arrowRight),
                child: SizedBox(
                  height: AnimeCard.height,
                  child: BlocBuilder<BatchBloc, BatchState>(
                    builder: (context, state) {
                      if (state is BatchLoding) {
                        return ListView.separated(
                          padding: EdgeInsets.symmetric(horizontal: 18),
                          scrollDirection: Axis.horizontal,
                          itemBuilder: (_, i) => AnimeCard.skeleton(),
                          separatorBuilder: (_, _) => const Gap(9),
                          itemCount: 6,
                        );
                      }
                      if (state is BatchLoaded) {
                        return ListView.separated(
                          padding: EdgeInsets.symmetric(horizontal: 18),
                          scrollDirection: Axis.horizontal,
                          itemBuilder: (_, i) =>
                              AnimeCard(item: state.animeList[i]),
                          separatorBuilder: (_, _) => const Gap(9),
                          itemCount: state.animeList.length,
                        );
                      }
                      if (state is BatchError) {
                        return Text(state.message);
                      }
                      return Text("no data");
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
