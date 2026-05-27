import 'package:kyounime_scraper/core/models/anime_source.dart';
import 'package:kyounime_scraper/core/models/anime_status.dart';
import 'package:kyounime_scraper/core/models/anime_type.dart';

class AnimeItem {
  final String title;
  final String url;
  final String id;
  final String poster;
  final String? cover;
  final AnimeSource source;
  final String? episode;
  final String? studio;
  final String? score;
  final AnimeStatus status;
  final AnimeType animeType;
  final DateTime? releaseDate;
  final List<String> genre;

  const AnimeItem({
    required this.title,
    required this.id,
    required this.url,
    required this.poster,
    required this.source,
    required this.status,
    required this.animeType,
    this.episode,
    this.cover,
    this.studio,
    this.score,
    this.releaseDate,
    this.genre = const [],
  });
}
