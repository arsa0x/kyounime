import 'package:kyounime_scraper/core/models/anime_source.dart';
import 'package:kyounime_scraper/core/models/anime_status.dart';
import 'package:kyounime_scraper/core/models/anime_type.dart';

class AnimeItem {
  final String title;
  final String url;
  final String poster;
  final AnimeSource source;
  final String? episode;
  final String? studio;
  final String? score;
  final AnimeStatus? status;
  final AnimeType? animeType;
  final DateTime? releaseDate;
  final List<String> genre;

  const AnimeItem({
    required this.title,
    required this.url,
    required this.poster,
    required this.source,
    this.status,
    this.animeType,
    this.episode,
    this.studio,
    this.score,
    this.releaseDate,
    this.genre = const [],
  });
}
