import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:kyounime/core/models/source_kind.dart';
import 'package:kyounime/data/fixtures.dart';
import 'package:kyounime/presentations/home/sections/trending_section.dart';
import 'package:kyounime/widgets/compact_card.dart';
import 'package:kyounime/widgets/skeleton.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.only(right: 14, left: 14, bottom: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "KyouNime",
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                ),
                IconButton(onPressed: () {}, icon: Icon(LucideIcons.search)),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 18,
                children: [
                  TrendingSection(
                    colors: colors,
                    selectedSource: AnimeSourceKind.alqanime,
                  ),

                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 9,
                    children: [
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 14),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            skeleton(
                              width: 120,
                              height: 24,
                              rounded: 8,
                              color: colors.primary,
                            ),
                            skeleton(
                              width: 24,
                              height: 24,
                              rounded: 8,
                              color: colors.primary,
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        height: 24,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: EdgeInsets.symmetric(horizontal: 14),
                          separatorBuilder: (context, index) => Gap(9),
                          itemBuilder: (context, index) => skeleton(
                            width: 86,
                            rounded: 8,
                            color: colors.primary,
                          ),
                          itemCount: 6,
                        ),
                      ),
                      SizedBox(
                        height: 186,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: EdgeInsets.symmetric(horizontal: 14),
                          separatorBuilder: (context, index) => Gap(9),
                          itemBuilder: (context, index) =>
                              CompactCard(ongoingAnimeList[index]),
                          itemCount: ongoingAnimeList.length,
                        ),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 9,
                    children: [
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 14),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            skeleton(
                              width: 120,
                              height: 24,
                              rounded: 8,
                              color: colors.primary,
                            ),
                            skeleton(
                              width: 24,
                              height: 24,
                              rounded: 8,
                              color: colors.primary,
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        height: 24,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: EdgeInsets.symmetric(horizontal: 14),
                          separatorBuilder: (context, index) => Gap(9),
                          itemBuilder: (context, index) => skeleton(
                            width: 86,
                            rounded: 8,
                            color: colors.primary,
                          ),
                          itemCount: 6,
                        ),
                      ),
                      SizedBox(
                        height: 186,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: EdgeInsets.symmetric(horizontal: 14),
                          separatorBuilder: (context, index) => Gap(9),
                          itemBuilder: (context, index) => skeleton(
                            width: 130,
                            rounded: 8,
                            color: colors.primary,
                          ),
                          itemCount: 8,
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
    );
  }
}
