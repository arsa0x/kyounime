import 'package:dio/dio.dart';
import 'package:kyounime/core/contracts/anime_contract.dart';
import 'package:kyounime/core/exceptions.dart';
import 'package:kyounime/core/models/anime.dart';
import 'package:kyounime/core/models/source_kind.dart';

class AnimeinSource
    implements
        AnimeContract,
        OngoingAnimeContract,
        CompleteAnimeContract,
        TrendingAnimeContract,
        AnimeSearchContract,
        AnimeEpisodeList,
        AnimeDetailContract {
  final Dio client;

  const AnimeinSource(this.client);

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
  Future<AnimePage<AnimeSummary>> search(String query, {int page = 1}) {
    throw UnimplementedError();
  }

  @override
  Future<AnimePage<AnimeSummary>> trending({int page = 1}) async {
    try {
      final response = await client.get(
        "/home/data",
        queryParameters: {"day": _getDay(), "limit": 6},
      );

      final List trending = response.data["data"]["hot"];

      return AnimePage(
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

  @override
  Future<AnimeDetail> detail(String id) async {
    try {
      final response = await client.get("/movie/detail/$id");

      final anime = response.data["data"]["movie"];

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
      );
    } on DioException catch (e) {
      throw NetworkException(e.message ?? "Network error");
    }
  }

  @override
  Future<AnimePage<AnimeEpisode>> episodeList(String id, {int page = 0}) async {
    try {
      final animeEpisode = await client.get("/movie/episode/$id?page=$page");
      final episodes = (animeEpisode.data["data"]["episode"] as List)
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

      return AnimePage(
        hasNext: episodes.length < 30 ? false : true,
        page: page,
        items: episodes,
      );
    } on DioException catch (e) {
      throw NetworkException(e.message ?? "Network error");
    }
  }

  @override
  Future<AnimePage<AnimeSummary>> complete({int page = 1}) {
    throw UnimplementedError();
  }

  @override
  Future<AnimePage<AnimeSummary>> ongoing({int page = 1}) {
    throw UnimplementedError();
  }
}
