import 'package:html/parser.dart';
import 'package:kyounime/data/sources/_base.dart';
import 'package:kyounime/domain/contracts/anime_contract.dart';
import 'package:kyounime/domain/models/anime_model.dart';
import 'package:kyounime/domain/models/pagination.dart';
import 'package:kyounime/domain/models/source_kind.dart';
import 'package:kyounime/domain/models/type_kind.dart';

class AlqanimeSource extends AnimeSourceBase
    implements
        TrendingAnimeContract,
        CompleteAnimeContract,
        OngoingAnimeContract {
  const AlqanimeSource({required super.client, required super.baseUrl});

  @override
  AnimeSourceKind get source => AnimeSourceKind.alqanime;

  @override
  Future<Pagination<AnimeSummaryModel>> trending({int page = 0}) async {
    final response = await get("/");
    final docs = parse(response.data);

    final items = docs.querySelectorAll(".listupd.popularslider article").map((
      el,
    ) {
      final anime = el.querySelector("div a");
      return AnimeSummaryModel(
        poster: anime?.querySelector("div.limit img")?.attributes["src"] ?? "",
        title: anime?.attributes["title"] ?? "",
        id: anime?.attributes["href"] ?? "",
        source: source,
        animeType: AnimeTypeKind.fromString(
          anime?.querySelector("div.limit div.typez")?.text ?? "",
        ),
      );
    }).toList();
    return Pagination<AnimeSummaryModel>(
      hasNext: false,
      items: items,
      page: page,
    );
  }

  @override
  Future<Pagination<AnimeSummaryModel>> complete({int page = 1}) async {
    final response = await get(
      "/advanced-search/page/$page/?status=completed&order=update",
    );
    final docs = parse(response.data);

    final items = docs.querySelectorAll(".listupd article").map((el) {
      final anime = el.querySelector("div a");

      return AnimeSummaryModel(
        poster: anime?.querySelector("div.limit img")?.attributes["src"] ?? "",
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
  Future<Pagination<AnimeSummaryModel>> ongoing({required int page}) async {
    final response = await get("/page/$page");
    final docs = parse(response.data);

    final items = docs
        .querySelectorAll(".bixbox.latestdark .listupd article")
        .map((el) {
          final anime = el.querySelector("div a");

          return AnimeSummaryModel(
            poster:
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
