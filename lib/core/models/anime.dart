import 'package:kyounime/core/models/source_kind.dart';
import 'package:kyounime/core/utils/pagination.dart';

class AnimeDetail {
  final String id;
  final String title;
  final AnimeSourceKind source;
  final String? alternativeTitle;
  final String? studio;
  final String? synopsis;
  final String? cover;
  final String? banner;
  final String? rating;
  final String? year;
  final int? totalEpisode;
  final AnimeTypeKind type;
  final AnimeStatusKind status;
  final List<AnimeGenre> genres;
  final Pagination<AnimeEpisode> episode;

  const AnimeDetail({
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
    this.cover,
    this.banner,
    this.totalEpisode,
  });
}

class AnimeSummary {
  final String id;
  final String title;
  final String cover;
  final AnimeTypeKind? animeType;
  final AnimeSourceKind source;

  const AnimeSummary({
    required this.id,
    required this.title,
    required this.source,
    required this.cover,
    this.animeType,
  });
}

// class AnimePage<T> {
//   final List<T> items;
//   final int page;
//   final bool hasNext;

//   const AnimePage({
//     required this.items,
//     required this.page,
//     required this.hasNext,
//   });
// }

class AnimeEpisode {
  final String animeId;
  final String title;
  final String? thumbnail;
  final Duration? duration;
  final DateTime? airedAt;

  const AnimeEpisode({
    required this.animeId,
    required this.title,
    this.thumbnail,
    this.duration,
    this.airedAt,
  });
}

class AnimeGenre {
  final String id;
  final String name;
  final AnimeSourceKind source;

  const AnimeGenre({
    required this.id,
    required this.name,
    required this.source,
  });
}

enum AnimeStatusKind {
  ongoing,
  complete,
  upcoming,
  unknown;

  static AnimeStatusKind fromString(String kind) {
    switch (kind.toLowerCase()) {
      case "ongoing":
        return AnimeStatusKind.ongoing;
      default:
        return AnimeStatusKind.unknown;
    }
  }
}

enum AnimeTypeKind {
  tv,
  ova,
  movie,
  unknown;

  static AnimeTypeKind fromString(String kind) {
    switch (kind.toLowerCase()) {
      case "series" || "tv":
        return AnimeTypeKind.tv;
      case "ova":
        return AnimeTypeKind.ova;
      default:
        return AnimeTypeKind.unknown;
    }
  }
}
