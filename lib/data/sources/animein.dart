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
  Future<AnimePage> search(String query, {int page = 1}) {
    throw UnimplementedError();
  }

  @override
  Future<AnimePage> trending({int page = 1}) async {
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
  Future<AnimeDetail> detail(AnimeSummary item) async {
    try {
      final response = await client.get("/movie/detail/${item.id}");

      final anime = response.data["data"]["movie"];
      // final List related = response.data["data"]["season"];

      // to do
      return AnimeDetail(
        // id: anime["id"],
        // title: item.title,
        // synopsis: anime["synopsis"],
        // source: source,
        // studio: anime["studio"],
        id: anime[""],
        title: anime[""],
        source: anime[""],
        alternativeTitle: anime[""],
        studio: anime[""],
        synopsis: anime[""],
        cover: anime[""],
        banner: anime[""],
        rating: anime[""],
        year: anime[""],
        totalEpisode: anime[""],
        type: anime[""],
        status: anime[""],
        genres: anime[""],
        episodes: anime[""],
      );
    } on DioException catch (e) {
      throw NetworkException(e.message ?? "Network error");
    }
  }

  @override
  Future<AnimePage> complete({int page = 1}) {
    throw UnimplementedError();
  }

  @override
  Future<AnimePage> ongoing({int page = 1}) {
    throw UnimplementedError();
  }
}
