import 'package:dio/dio.dart';
import 'package:kyounime_scraper/sources/_base.dart';
import 'package:kyounime_scraper/contracts/anime_contract.dart';
import 'package:kyounime_scraper/models/anime_model.dart';
import 'package:kyounime_scraper/models/pagination.dart';
import 'package:kyounime_scraper/models/source_kind.dart';
import 'package:kyounime_scraper/models/status_kind.dart';
import 'package:kyounime_scraper/models/type_kind.dart';
import 'package:kyounime_scraper/video_extractor_registry.dart';

class AnimeinSource extends AnimeSourceBase
    implements
        AnimeOngoingContract,
        AnimeTrendingContract,
        AnimeSearchContract,
        AnimeDetailContract {
  AnimeinSource({
    required super.baseUrl,
    required super.client,
    super.requestOptions,
  });

  @override
  VideoExtractorRegistry get extractors =>
      VideoExtractorRegistry(client: client);

  Future<Map<String, dynamic>>? _homeDataFuture;

  Future<Map<String, dynamic>> _getHomeData() async {
    final existing = _homeDataFuture;

    if (existing != null) {
      return existing;
    }

    final future = _fetchHomeData();

    try {
      return await future;
    } catch (_) {
      _homeDataFuture = null;
      rethrow;
    }
  }

  Future<Map<String, dynamic>> _fetchHomeData() async {
    final response = await get(
      "/home/data",
      queryParameters: {"day": _getDay(), "limit": 6},
    );

    return response.data["data"] as Map<String, dynamic>;
  }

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
  Future<Pagination<AnimeSummaryModel>> search(
    String query, {
    int page = 0,
  }) async {
    final response = await get(
      "/explore/movie?page=$page&sort=views&keyword=$query",
    );

    final data = response.data["data"]["movie"] as List;

    return Pagination(
      hasNext: false,
      page: page,
      items: data
          .map(
            (d) => AnimeSummaryModel(
              title: d["title"],
              id: d["id"],
              poster: d["image_poster"],
              banner: d["image_cover"],
              source: source,
              animeType: AnimeTypeKind.fromString(d["type"]),
            ),
          )
          .toList(),
    );
  }

  @override
  Future<Pagination<AnimeSummaryModel>> trending({int page = 1}) async {
    try {
      final data = await _getHomeData();

      final List trending = data["hot"];

      return Pagination(
        hasNext: false,
        page: page,
        items: trending
            .map(
              (e) => AnimeSummaryModel(
                source: source,
                poster: e["image_poster"],
                banner: e["image_cover"],
                id: e["id"],
                animeType: AnimeTypeKind.fromString(e["type"]),
                title: e["title"],
              ),
            )
            .toList(),
      );
    } on DioException catch (e) {
      throw Exception(e.message ?? "Network error");
    }
  }

  Future<List<AnimeEpisodeModel>> _getEpisodes(String id, int page) async {
    final episodeResponse = await get("/movie/episode/$id?page=$page");
    return (episodeResponse.data["data"]["episode"] as List)
        .map(
          (e) => AnimeEpisodeModel(
            id: e["id"],
            title: e["title"],
            // opt
            thumbnail: e["image"],
            // duration: ,
            // airedAt: DateTime e["key_time"],
          ),
        )
        .toList()
        .reversed
        .toList();
  }

  Future<Pagination<AnimeEpisodeModel>> _getPaginatedEpisodes(
    String id,
    int page,
  ) async {
    try {
      final episodes = await _getEpisodes(id, page);

      return Pagination<AnimeEpisodeModel>(
        items: episodes,
        hasNext: episodes.length >= 30,
        page: page,
        fetch: (nextPage) => _getPaginatedEpisodes(id, nextPage),
      );
    } on DioException catch (e) {
      throw Exception(e.message ?? "Network error");
    }
  }

  @override
  Future<AnimeDetailModel> detail(String id) async {
    try {
      final animeResponse = await get("/movie/detail/$id");
      final anime = animeResponse.data["data"]["movie"];
      final eps = await _getPaginatedEpisodes(id, 0);

      return AnimeDetailModel(
        id: anime["id"],
        title: anime["title"],
        source: source,
        alternativeTitle: anime["synonyms"],
        studio: anime["studio"],
        synopsis: anime["synopsis"],
        poster: anime["image_poster"],
        banner: anime["image_cover"],
        // rating: ,
        year: anime["year"],
        // totalEpisode: ,
        type: AnimeTypeKind.fromString(anime["type"]),
        status: AnimeStatusKind.fromString(anime["status"]),
        genres: (anime["genre"] as String)
            .split(",")
            .map((e) => AnimeGenreModel(id: e, name: e, source: source))
            .toList(),
        episode: eps,
      );
    } on DioException catch (e) {
      throw Exception(e.message ?? "Network error");
    }
  }

  @override
  Future<Pagination<AnimeSummaryModel>> ongoing({int page = 1}) async {
    try {
      final data = await _getHomeData();
      final List ongoing = data["today"];

      return Pagination(
        hasNext: false,
        page: page,
        items: ongoing
            .map(
              (e) => AnimeSummaryModel(
                source: source,
                poster: e["image_poster"],
                id: e["id"],
                animeType: AnimeTypeKind.fromString(e["type"]),
                title: e["title"],
              ),
            )
            .toList(),
      );
    } on DioException catch (e) {
      throw Exception(e.message ?? "Network error");
    }
  }
}
