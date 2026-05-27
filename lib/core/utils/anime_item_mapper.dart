import 'package:kyounime/core/databases/anime_item_db.dart';
import 'package:kyounime_scraper/core/models/anime_item.dart';

extension AnimeItemMapper on AnimeItem {
  AnimeItemDb toDb() {
    return AnimeItemDb()
      ..title = title
      ..url = url
      ..id = id
      ..poster = poster
      ..cover = cover
      ..source = source
      ..episode = episode
      ..studio = studio
      ..score = score
      ..status = status
      ..animeType = animeType
      ..releaseDate = releaseDate
      ..genre = genre;
  }
}

extension AnimeItemDbMapper on AnimeItemDb {
  AnimeItem toModel() {
    return AnimeItem(
      title: title,
      url: url,
      id: id,
      poster: poster,
      cover: cover,
      source: source,
      episode: episode,
      studio: studio,
      score: score,
      status: status,
      animeType: animeType,
      releaseDate: releaseDate,
      genre: genre,
    );
  }
}
