import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:kyounime/core/widgets/skeleton.dart';
import 'package:kyounime_scraper/core/models/anime_item.dart';

class AnimeCard extends StatelessWidget {
  static const width = 130.0;
  static const aspectRatio = 3 / 4;
  static const titleHeight = 34.0;
  static const spacing = 8.0;

  static double get height => (width / aspectRatio) + titleHeight + spacing;

  const AnimeCard({super.key, required this.item});

  final AnimeItem item;

  static Widget skeleton() {
    return SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          AspectRatio(
            aspectRatio: aspectRatio,
            child: Skeleton(height: 12, width: width),
          ),
          Skeleton(height: 10, width: width - width / 3),
          Skeleton(height: 10, width: width - width / 5),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        context.push("/detail/${item.id}", extra: item);
      },
      child: SizedBox(
        width: width,
        child: Column(
          spacing: spacing,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: AspectRatio(
                aspectRatio: aspectRatio,
                child: Image.network(item.poster, fit: BoxFit.cover),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
