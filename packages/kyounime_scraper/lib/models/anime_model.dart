import 'package:kyounime_scraper/models/pagination.dart';
import 'package:kyounime_scraper/models/source_kind.dart';
import 'package:kyounime_scraper/models/status_kind.dart';
import 'package:kyounime_scraper/models/type_kind.dart';

class AnimeDetailModel {
  final String id;
  final String title;
  final AnimeSourceKind source;
  final String? alternativeTitle;
  final String? studio;
  final String? synopsis;
  final String? poster;
  final String? banner;
  final String? rating;
  final String? year;
  final int? totalEpisode;
  final AnimeTypeKind type;
  final AnimeStatusKind status;
  final List<AnimeGenreModel> genres;
  final Pagination<AnimeEpisodeModel> episode;

  const AnimeDetailModel({
    required this.id,
    required this.title,
    required this.type,
    required this.status,
    required this.source,
    required this.episode,
    this.genres = const [],
    this.rating,
    this.year,
    this.alternativeTitle,
    this.studio,
    this.synopsis,
    this.poster,
    this.banner,
    this.totalEpisode,
  });
}

class AnimeSummaryModel {
  final String id;
  final String title;
  final String poster;
  final String? banner;
  final AnimeTypeKind? animeType;
  final AnimeSourceKind source;

  const AnimeSummaryModel({
    required this.id,
    required this.title,
    required this.source,
    required this.poster,
    this.animeType,
    this.banner,
  });
}

class AnimeEpisodeModel {
  final String id;
  final String title;
  final String? thumbnail;
  final Duration? duration;
  final DateTime? airedAt;

  const AnimeEpisodeModel({
    required this.id,
    required this.title,
    this.thumbnail,
    this.duration,
    this.airedAt,
  });
}

class AnimeGenreModel {
  final String id;
  final String name;
  final AnimeSourceKind source;

  const AnimeGenreModel({
    required this.id,
    required this.name,
    required this.source,
  });
}

enum AnimeVideoFormat { hls, mp4, dash, unknown }

class AnimeVideoSourceModel {
  final String server;
  final String url;
  final AnimeVideoFormat format;
  final String? quality;
  final String? referer;

  const AnimeVideoSourceModel({
    required this.server,
    required this.url,
    this.quality,
    this.referer,
    this.format = AnimeVideoFormat.unknown,
  });
}

class AnimeStreamModel {
  final String title;
  final AnimeSourceKind source;
  final List<AnimeVideoSourceModel> sources;

  const AnimeStreamModel({
    required this.title,
    required this.source,
    required this.sources,
  });
}

class ResolvedAnimeStreamModel {
  final String url;
  final Map<String, String> headers;

  const ResolvedAnimeStreamModel({required this.url, this.headers = const {}});
}
