import 'package:dio/dio.dart';
import 'package:kyounime/content/domain/contracts/anime_contract.dart';
import 'package:kyounime/content/domain/models/anime_model.dart';
import 'package:kyounime/content/domain/models/pagination.dart';
import 'package:kyounime/content/domain/models/source_kind.dart';
import 'package:kyounime/content/domain/models/status_kind.dart';
import 'package:kyounime/content/domain/models/type_kind.dart';
import 'package:kyounime/content/sources/_base.dart';
import 'package:kyounime/core/exception.dart';

class AnimeinSource extends AnimeSourceBase
    implements
        OngoingAnimeContract,
        CompleteAnimeContract,
        TrendingAnimeContract,
        AnimeSearchContract,
        AnimeDetailContract {
  const AnimeinSource({required super.baseUrl, required super.client});

  String _getDay() {
    const List<String> day = [
      "SENIN",
      "SELASA",
      "RABU",
      "KAMIS",
      "JUMAT",
      "SABTU",
      "MINGGU",
    ];
    return day[DateTime.now().weekday - 1];
  }

  @override
  AnimeSourceKind get source => AnimeSourceKind.animein;

  @override
  Future<Pagination<AnimeSummary>> search(String query, {int page = 1}) {
    throw UnimplementedError();
  }

  @override
  Future<Pagination<AnimeSummary>> trending({int page = 1}) async {
    try {
      final response = await client.get(
        "/home/data",
        queryParameters: {"day": _getDay(), "limit": 6},
      );

      final List trending = response.data["data"]["hot"];

      return Pagination(
        hasNext: false,
        page: 1,
        items: trending
            .map(
              (e) => AnimeSummary(
                source: source,
                cover: e["image_cover"],
                id: e["id"],
                animeType: AnimeTypeKind.fromString(e["type"]),
                title: e["title"],
              ),
            )
            .toList(),
      );
    } on DioException catch (e) {
      throw NetworkException(e.message ?? "Network error");
    }
  }

  Future<List<AnimeEpisode>> _getEpisodes(String id, int page) async {
    final episodeResponse = await client.get("/movie/episode/$id?page=$page");
    return (episodeResponse.data["data"]["episode"] as List)
        .map(
          (e) => AnimeEpisode(
            animeId: e["id"],
            title: e["title"],
            // opt
            thumbnail: e["image"],
            // duration: ,
            // airedAt: DateTime e["key_time"],
          ),
        )
        .toList();
  }

  Future<Pagination<AnimeEpisode>> _getPaginatedEpisodes(
    String id,
    int page,
  ) async {
    try {
      final episodes = await _getEpisodes(id, page);

      return Pagination<AnimeEpisode>(
        items: episodes,
        hasNext: episodes.length >= 30,
        page: page,
        fetch: (nextPage) => _getPaginatedEpisodes(id, nextPage),
      );
    } on DioException catch (e) {
      throw NetworkException(e.message ?? "Network error");
    }
  }

  @override
  Future<AnimeDetail> detail(String id) async {
    try {
      final animeResponse = await client.get("/movie/detail/$id");
      final anime = animeResponse.data["data"]["movie"];
      final eps = await _getPaginatedEpisodes(id, 0);

      return AnimeDetail(
        id: anime["id"],
        title: anime["title"],
        source: source,
        alternativeTitle: anime["synonyms"],
        studio: anime["studio"],
        synopsis: anime["synopsis"],
        cover: anime["image_cover"],
        banner: anime["image_poster"],
        // rating: ,
        year: anime["year"],
        // totalEpisode: ,
        type: AnimeTypeKind.fromString(anime["type"]),
        status: AnimeStatusKind.fromString(anime["status"]),
        genres: (anime["genre"] as String)
            .split(",")
            .map((e) => AnimeGenre(id: e, name: e, source: source))
            .toList(),
        episode: eps,
      );
    } on DioException catch (e) {
      throw NetworkException(e.message ?? "Network error");
    }
  }

  @override
  Future<Pagination<AnimeSummary>> complete({int page = 1}) {
    throw UnimplementedError();
  }

  @override
  Future<Pagination<AnimeSummary>> ongoing({int page = 1}) {
    throw UnimplementedError();
  }
}
