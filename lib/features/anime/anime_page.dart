import 'dart:async';

import 'package:kyounime/features/anime/anime_controller.dart';
import 'package:kyounime/shared/widgets/compact_card.dart';
import 'package:kyounime/shared/widgets/content_page_components.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;

import 'package:material_ui/material_ui.dart';

class AnimePage extends StatefulWidget {
  const AnimePage({super.key});
  @override
  State<AnimePage> createState() => _AnimePageState();
}

const mockSources = ["Otakudesu", "Animein", "Kusonime"];
const List<rust.ContentSummary> mockContentSummary = [
  rust.ContentSummary(
    id: "anime-1",
    title: "Anime 1",
    cover: "http://localhost:8000/1.jpg",
    banner: "http://localhost:8000/denia.jpg",
  ),
  rust.ContentSummary(
    id: "anime-2",
    title: "Anime 2",
    cover: "http://localhost:8000/2.jpg",
    banner: "http://localhost:8000/lily.jpg",
  ),
  rust.ContentSummary(
    id: "anime-3",
    title: "Anime 3",
    cover: "http://localhost:8000/3.jpg",
    banner: "http://localhost:8000/serika.jpg",
  ),
  rust.ContentSummary(
    id: "anime-4",
    title: "Anime 4",
    cover: "http://localhost:8000/4.jpg",
    // banner: "http://localhost:8000/4.jpg",
  ),
];

class _AnimePageState extends State<AnimePage> {
  late final AnimeController controller;

  @override
  void initState() {
    super.initState();
    controller = AnimeController();
    unawaited(controller.initialize());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Anime')),
      body: RefreshIndicator(
        onRefresh: controller.refresh,
        child: ListView(
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          children: [
            // TRENDING (CAROUSEL)
            SourceFilter(items: mockSources),
            SizedBox(height: 8),
            ContentCarousel(items: mockContentSummary),

            // ONGOING (HORIZONTAL CARD)
            SizedBox(height: 14),
            SourceFilter(items: mockSources),
            SizedBox(height: 8),
            SizedBox(
              height: 186,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemBuilder: (context, index) =>
                    CompactCard(mockContentSummary[index]),
                itemCount: mockContentSummary.length,
                separatorBuilder: (context, index) => SizedBox(width: 12),
              ),
            ),

            // COMPLETE (HORIZONTAL CARD)
            SizedBox(height: 14),
            SourceFilter(items: mockSources),
            SizedBox(height: 8),
            SizedBox(
              height: 186,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemBuilder: (context, index) =>
                    CompactCard(mockContentSummary[index]),
                itemCount: mockContentSummary.length,
                separatorBuilder: (context, index) => SizedBox(width: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SourceFilter extends StatelessWidget {
  const SourceFilter({super.key, required this.items});
  final List<dynamic> items;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: 8,
      children: items
          .map(
            (item) => ContentFilterChip(
              label: item,
              selected: item == "Otakudesu" ? true : false,
              onTap: () {},
            ),
          )
          .toList(),
    );
  }
}

class ContentCarousel extends StatelessWidget {
  const ContentCarousel({super.key, required this.items, this.onItemTap});

  final List<rust.ContentSummary> items;
  final void Function(rust.ContentSummary item)? onItemTap;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const SizedBox.shrink();
    }

    return SizedBox(
      height: 216,
      child: CarouselView.weighted(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        flexWeights: const [1],
        itemSnapping: true,
        onTap: (index) => onItemTap?.call(items[index]),
        children: items.map((item) {
          final imageNetwork = item.banner ?? item.cover;

          return Stack(
            fit: StackFit.expand,
            children: [
              if (imageNetwork == null)
                Container(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  alignment: Alignment.center,
                  child: const Icon(Icons.broken_image_outlined),
                )
              else
                Image.network(
                  imageNetwork,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Container(
                    color: Theme.of(context)
                        .colorScheme
                        .surfaceContainerHighest,
                    alignment: Alignment.center,
                    child: const Icon(Icons.broken_image_outlined),
                  ),
                ),

              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.black87],
                    stops: [0.45, 1.0],
                  ),
                ),
              ),

              Positioned(
                left: 16,
                right: 16,
                bottom: 14,
                child: Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }
}
