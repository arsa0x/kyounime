import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:kyounime/app/routes/app_route_names.dart';
import 'package:kyounime/widgets/image_network.dart';
import 'package:kyounime/widgets/skeleton.dart';
import 'package:kyounime_scraper/models/anime_model.dart';

class CompactCardSkeleton extends StatelessWidget {
  const CompactCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      width: 130,
      height: 190,
      decoration: BoxDecoration(
        border: Border.all(color: colors.outline, width: 1.2),
        borderRadius: BorderRadius.circular(10),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: skeleton(color: colors.surfaceContainerHighest),
      ),
    );
  }
}

class CompactCard extends StatelessWidget {
  final AnimeSummaryModel content;

  const CompactCard(this.content, {super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return InkWell(
      onTap: () => context.pushNamed(
        AppRouteNames.animeDetail,
        pathParameters: {
          'source': content.source.name,
          'id': content.id,
        },
      ),
      child: Container(
        width: 130,
        height: 190,
        decoration: BoxDecoration(
          border: Border.all(color: colors.outline, width: 1.2),
          borderRadius: BorderRadius.circular(10),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(9),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ImageNetwork(content.poster, source: content.source),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(10, 32, 10, 10),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Color(0xDD000000)],
                    ),
                  ),
                  child: Text(
                    content.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
