import 'package:dio/dio.dart';
import 'package:html/parser.dart' as html;
import 'package:kyounime_scraper/core/interfaces/provider.dart';
import 'package:kyounime_scraper/core/models/anime_item.dart';
import 'package:kyounime_scraper/core/models/anime_source.dart';
import 'package:kyounime_scraper/core/models/anime_status.dart';
import 'package:kyounime_scraper/core/models/anime_type.dart';

class Otakudesu extends Provider
    implements SearchProvider, OngoingProvider, BatchProvider {
  late final Dio _dio;

  Otakudesu(super.client) {
    _dio = client.createDio(
      baseUrl: "https://otakudesu.blog",
      headers: {
        "User-Agent":
            "Mozilla/5.0 (X11; Linux x86_64; rv:151.0) Gecko/20100101 Firefox/151.0",
      },
    );
  }

  @override
  AnimeSource get source => AnimeSource.otakudesu;

  @override
  Future<List<AnimeItem>> ongoing({int page = 1}) async {
    final response = await _dio.get("/ongoing-anime/page/$page/");
    final document = html.parse(response.data);
    final elements = document.querySelectorAll(".rapi .venz ul li .detpost");
    return elements.map((element) {
      final String url =
          element.querySelector(".thumb a")?.attributes["href"] ?? "";
      return AnimeItem(
        animeType: AnimeType.unknown,
        status: AnimeStatus.ongoing,
        poster:
            element.querySelector(".thumb a .thumbz img")?.attributes["src"] ??
            "",
        source: AnimeSource.otakudesu,
        title: element.querySelector("h2.jdlflm")?.text.trim() ?? "",
        url: url,
        id: Uri.parse(
          url,
        ).pathSegments.lastWhere((element) => element.isNotEmpty),
        episode: element.querySelector(".epz")?.text.trim(),
      );
    }).toList();
  }

  @override
  Future<List<AnimeItem>> batch({int page = 1}) async {
    final response = await _dio.get("/complete-anime/page/$page/");
    final document = html.parse(response.data);
    final elements = document.querySelectorAll(".rapi .venz ul li .detpost");
    return elements.map((element) {
      final String url =
          element.querySelector(".thumb a")?.attributes["href"] ?? "";
      return AnimeItem(
        animeType: AnimeType.unknown,
        status: AnimeStatus.completed,
        url: url,
        id: Uri.parse(
          url,
        ).pathSegments.lastWhere((element) => element.isNotEmpty),
        poster:
            element.querySelector(".thumb a .thumbz img")?.attributes["src"] ??
            "",
        episode: element.querySelector(".epz")?.text.trim(),
        title: element.querySelector("h2.jdlflm")?.text.trim() ?? "",
        score: element.querySelector(".epztipe")?.text.trim(),
        source: AnimeSource.otakudesu,
      );
    }).toList();
  }

  @override
  Future<List<AnimeItem>> search(String query, {int page = 1}) async {
    final response = await _dio.get(
      "/",
      queryParameters: {"s": query, "post_type": "anime"},
    );
    final document = html.parse(response.data);
    final elements = document.querySelectorAll("ul.chivsrc li");
    return elements.map((element) {
      final String url =
          element.querySelector("h2 a")?.attributes["href"] ?? "";
      return AnimeItem(
        animeType: AnimeType.unknown,
        status: AnimeStatus.unknown,
        url: url,
        id: Uri.parse(
          url,
        ).pathSegments.lastWhere((element) => element.isNotEmpty),
        poster: element.querySelector("img")?.attributes["src"] ?? "",
        source: AnimeSource.otakudesu,
        title: element.querySelector("h2 a")?.text.trim() ?? "",
      );
    }).toList();
  }
}
