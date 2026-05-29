import 'package:dio/dio.dart';
import 'package:kyounime_scraper/core/interfaces/exception.dart';
import 'package:kyounime_scraper/core/interfaces/provider.dart';
import 'package:kyounime_scraper/core/models/anime.dart';
import 'package:kyounime_scraper/core/models/anime_episode.dart';
import 'package:kyounime_scraper/core/models/anime_item.dart';
import 'package:kyounime_scraper/core/models/anime_source.dart';
import 'package:kyounime_scraper/core/models/anime_status.dart';
import 'package:kyounime_scraper/core/models/anime_stream.dart';
import 'package:kyounime_scraper/core/models/anime_type.dart';

class Animein extends Provider
    implements
        SearchProvider,
        DetailProvider,
        EpisodeProvider,
        StreamProvider,
        TrendingProvider {
  late final Dio _dio;
  final DateTime now = DateTime.now();

  Animein(super.client) {
    _dio = client.createDio(
      baseUrl: "https://animeinweb.com/api/proxy/3/2",
      headers: {
        "Referer": "https://animeinweb.com/",
        "Host": "animeinweb.com",
        "User-Agent":
            "Mozilla/5.0 (X11; Linux x86_64; rv:151.0) Gecko/20100101 Firefox/151.0",
        "x-proxy-secret": "animein-secure-proxy-key-123",
      },
      useCookie: true,
    );
  }

  @override
  AnimeSource get source => AnimeSource.animein;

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
  Future<List<AnimeItem>> trending() async {
    final response = await _dio.get(
      "/home/data",
      queryParameters: {"day": _getDay(), "limit": 6},
    );

    final List hot = response.data["data"]["hot"];

    return hot
        .map(
          (h) => AnimeItem(
            poster: h["image_poster"],
            cover: h["image_cover"],
            source: AnimeSource.animein,
            title: h["title"],
            url: h["id"],
            id: h["id"],
            animeType: AnimeType.fromString(h["type"]),
            releaseDate: DateTime.parse(h["aired_start"]),
            status: AnimeStatus.fromString(h["status"]),
            genre: h["genre"].split(","),
          ),
        )
        .toList();
  }

  @override
  Future<AnimeStream> stream(Episode episode) async {
    try {
      final response = await _dio.get(
        "${_dio.options.baseUrl}/episode/streamnew/${episode.url}",
      );

      final List source = response.data["data"]["server"];

      return AnimeStream(
        sources: source.map((s) {
          final url = s["link"];
          return VideoSource(
            format: VideoFormat.fromString(url),
            label: episode.title,
            provider: s["name"],
            quality: VideoQuality.fromString(s["quality"]),
            url: url,
          );
        }).toList(),
      );
    } on DioException catch (e) {
      throw NetworkException(e.message ?? "Network error");
    }
  }

  @override
  Future<Anime> detail(AnimeItem item) async {
    try {
      final String base = _dio.options.baseUrl;
      final response = await _dio.get("$base/movie/detail/${item.url}");

      final anime = response.data["data"]["movie"];
      final List related = response.data["data"]["season"];

      return Anime(
        url: anime["id"],
        title: item.title,
        synopsis: anime["synopsis"],
        poster: item.poster,
        day: anime["day"],
        source: source,
        studio: anime["studio"],
        status: item.status,
        animeType: item.animeType,
        genres: item.genre,
        releaseDate: item.releaseDate,
        relatedAnime: related
            .map(
              (r) => RelatedAnime(
                url: r["id"],
                title: r["title"],
                poster: r["image_poster"],
              ),
            )
            .toList(),
      );
    } on DioException catch (e) {
      throw NetworkException(e.message ?? "Network error");
    }
  }

  @override
  Future<List<AnimeItem>> search(String query, {int page = 0}) async {
    try {
      final response = await _dio.get(
        "/explore/movie",
        queryParameters: {"page": page, "sort": "views", "keyword": query},
      );

      final List movies = response.data["data"]["movie"];

      final List<AnimeItem> result = movies
          .map(
            (anime) => AnimeItem(
              title: anime["title"],
              url: anime["id"],
              id: anime["id"],
              poster: anime["image_poster"],
              source: AnimeSource.animein,
              status: AnimeStatus.fromString(anime["status"]),
              animeType: AnimeType.fromString(anime["type"]),
              releaseDate: DateTime.parse(anime["aired_start"]),
              genre: anime["genre"].split(","),
            ),
          )
          .toList();

      return result;
    } on DioException catch (e) {
      throw NetworkException(e.message ?? "Network error");
    }
  }

  @override
  Future<AnimeEpisode> episode(String url, {int page = 0}) async {
    try {
      final String base = _dio.options.baseUrl;
      final response = await _dio.get(
        "$base/movie/episode/$url",
        queryParameters: {"page": page},
      );

      final List lists = response.data["data"]["episode"];

      return AnimeEpisode(
        currentPage: page,
        items: lists
            .map(
              (eps) => Episode(
                title: eps["title"],
                url: eps["id"],
                thumbnail: eps["image"],
              ),
            )
            .toList(),
      );
    } on DioException catch (e) {
      throw NetworkException(e.message ?? "Network error");
    }
  }
}
