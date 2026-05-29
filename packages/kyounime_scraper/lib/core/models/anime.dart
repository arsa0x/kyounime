import 'package:kyounime_scraper/core/models/anime_source.dart';
import 'package:kyounime_scraper/core/models/anime_status.dart';
import 'package:kyounime_scraper/core/models/anime_type.dart';

class Anime {
  final String url;
  final String title;
  final String? synopsis;
  final String? studio;
  final String? day;
  final String poster;
  final AnimeStatus? status;
  final AnimeSource source;
  final AnimeType? animeType;
  final List<String> genres;
  final double? score;
  final DateTime? releaseDate;
  final List<RelatedAnime> relatedAnime;

  const Anime({
    required this.url,
    required this.title,
    required this.poster,
    required this.source,
    this.status,
    this.day,
    this.studio,
    this.animeType,
    this.synopsis,
    this.score,
    this.releaseDate,
    this.relatedAnime = const [],
    this.genres = const [],
  });
}

class RelatedAnime {
  final String url;
  final String title;
  final String poster;

  RelatedAnime({required this.url, required this.title, required this.poster});
}
