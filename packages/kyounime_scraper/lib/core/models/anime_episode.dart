class AnimeEpisode {
  final List<Episode> items;
  final int currentPage;

  const AnimeEpisode({required this.currentPage, required this.items});
}

class Episode {
  final String title;
  final String url;
  final String? thumbnail;

  const Episode({required this.url, required this.title, this.thumbnail});
}
