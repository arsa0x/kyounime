import 'package:dio/dio.dart';
import 'package:kyounime/core/contracts/anime_contract.dart';
import 'package:kyounime/core/models/anime.dart';
import 'package:kyounime/core/models/source_kind.dart';
import 'package:kyounime/core/utils/pagination.dart';
import 'package:html/parser.dart' as html;

class AlqanimeSource
    implements
        AnimeContract,
        TrendingAnimeContract,
        CompleteAnimeContract,
        OngoingAnimeContract {
  final Dio client;

  const AlqanimeSource(this.client);

  @override
  AnimeSourceKind get source => AnimeSourceKind.alqanime;

  @override
  Future<Pagination<AnimeSummary>> trending({int page = 0}) async {
    final response = await client.get("/");
    final docs = html.parse(response.data);

    final items = docs.querySelectorAll(".listupd.popularslider article").map((
      el,
    ) {
      final anime = el.querySelector("div a");
      return AnimeSummary(
        cover: anime?.querySelector("div.limit img")?.attributes["src"] ?? "",
        title: anime?.attributes["title"] ?? "",
        id: anime?.attributes["href"] ?? "",
        source: source,
        animeType: AnimeTypeKind.fromString(
          anime?.querySelector("div.limit div.typez")?.text ?? "",
        ),
      );
    }).toList();
    return Pagination<AnimeSummary>(hasNext: false, items: items, page: page);
  }

  @override
  Future<Pagination<AnimeSummary>> complete({int page = 1}) async {
    final response = await client.get(
      "/advanced-search/page/$page/?status=completed&order=update",
    );
    final docs = html.parse(response.data);

    final items = docs.querySelectorAll(".listupd article").map((el) {
      final anime = el.querySelector("div a");

      return AnimeSummary(
        cover: anime?.querySelector("div.limit img")?.attributes["src"] ?? "",
        title: anime?.attributes["title"] ?? "",
        id: anime?.attributes["href"] ?? "",
        source: source,
        animeType: AnimeTypeKind.fromString(
          anime?.querySelector("div.limit div.typez")?.text ?? "",
        ),
      );
    }).toList();

    return Pagination(
      hasNext: true,
      items: items,
      page: page,
      // fetch: (page) async {
      // to do
      // },
    );
  }

  @override
  Future<Pagination<AnimeSummary>> ongoing({required int page}) async {
    final response = await client.get("/page/$page");
    final docs = html.parse(response.data);

    final items = docs
        .querySelectorAll(".bixbox.latestdark .listupd article")
        .map((el) {
          final anime = el.querySelector("div a");

          return AnimeSummary(
            cover:
                anime?.querySelector("div.limit img")?.attributes["src"] ?? "",
            title: anime?.attributes["title"] ?? "",
            id: anime?.attributes["href"] ?? "",
            source: source,
            animeType: AnimeTypeKind.fromString(
              anime?.querySelector("div.limit div.typez")?.text ?? "",
            ),
          );
        })
        .toList();

    return Pagination(
      hasNext: true,
      items: items,
      page: page,
      // fetch: (page) async {
      // to do
      // },
    );
  }
}
