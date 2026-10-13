import 'package:kyounime/domain/models/pagination.dart';
import 'package:kyounime/domain/models/source_kind.dart';
import 'package:kyounime/domain/models/status_kind.dart';
import 'package:kyounime/domain/models/type_kind.dart';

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
  final String episodeId;
  final String title;
  final String? thumbnail;
  final Duration? duration;
  final DateTime? airedAt;

  const AnimeEpisodeModel({
    required this.episodeId,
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
  final String url;
  final AnimeVideoFormat format;
  final String? quality;
  final Map<String, String> headers;

  const AnimeVideoSourceModel({
    required this.url,
    this.quality,
    this.format = AnimeVideoFormat.unknown,
    this.headers = const {},
  });
}

class AnimeStreamModel {
  final String title;
  final String id;
  final AnimeSourceKind source;
  final List<AnimeVideoSourceModel> sources;

  const AnimeStreamModel({
    required this.title,
    required this.id,
    required this.source,
    required this.sources,
  });
}
