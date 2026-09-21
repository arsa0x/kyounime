import 'package:flutter/material.dart';
import 'package:kyounime/core/models/source_kind.dart';
import 'package:kyounime/presentations/home/sections/complete_section.dart';
import 'package:kyounime/presentations/home/sections/ongoing_section.dart';
import 'package:kyounime/presentations/home/sections/trending_section.dart';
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
                  OngoingSection(colors: colors),
                  CompleteSection(colors: colors),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
