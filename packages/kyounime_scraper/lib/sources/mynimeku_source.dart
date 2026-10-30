import 'package:html/dom.dart';
import 'package:html/parser.dart';
import 'package:kyounime_scraper/sources/_base.dart';
import 'package:kyounime_scraper/contracts/anime_contract.dart';
import 'package:kyounime_scraper/models/anime_model.dart';
import 'package:kyounime_scraper/models/pagination.dart';
import 'package:kyounime_scraper/models/source_kind.dart';
import 'package:kyounime_scraper/models/type_kind.dart';
import 'package:kyounime_scraper/video_extractor_registry.dart';

class MynimekuSource extends AnimeSourceBase
    implements AnimeOngoingContract, AnimeSearchContract {
  const MynimekuSource({required super.client, required super.baseUrl});

  @override
  AnimeSourceKind get source => AnimeSourceKind.mynimeku;

  @override
  VideoExtractorRegistry get extractors =>
      VideoExtractorRegistry(client: client);

  @override
  Future<Pagination<AnimeSummaryModel>> ongoing({int page = 1}) async {
    final response = await get("/latest-series/page/$page/");
    final docs = parse(response.data);

    final items = docs
        .querySelectorAll(".mynimeku-update-feed__list article")
        .map((el) {
          return AnimeSummaryModel(
            id: el.querySelector("a")?.attributes["href"] ?? "",
            title:
                el
                    .querySelector("div a.mynimeku-update-feed__series-title")
                    ?.text
                    .trim() ??
                "",
            poster: el.querySelector("a img")?.attributes["src"] ?? "",
            animeType: AnimeTypeKind.fromString(
              el
                      .querySelector(
                        "div div.mynimeku-update-feed__badges span",
                      )
                      ?.text
                      .trim() ??
                  "",
            ),
            source: source,
          );
        })
        .toList();

    return Pagination(
      hasNext: isHaveNextPage(docs),
      items: items,
      page: page,
      fetch: (page) => ongoing(page: page),
    );
  }

  bool isHaveNextPage(Document docs) =>
      docs
          .querySelectorAll("a.mynimeku-search-feed__page-link.is-arrow")
          .last
          .text
          .trim() ==
      "Next";

  @override
  Future<Pagination<AnimeSummaryModel>> search(
    String query, {
    int page = 1,
  }) async {
    final response = await get("/search/$query/page/$page/");
    final docs = parse(response.data);

    return Pagination(
      hasNext: isHaveNextPage(docs),
      page: page,
      items: docs
          .querySelectorAll(".mynimeku-search-feed__list article")
          .map(
            (el) => AnimeSummaryModel(
              id:
                  el
                      .querySelector("a.mynimeku-search-feed__cover")
                      ?.attributes["href"] ??
                  "",
              poster:
                  el
                      .querySelector(".mynimeku-search-feed__cover img")
                      ?.attributes["src"] ??
                  "",
              source: source,
              title:
                  el
                      .querySelector(".mynimeku-search-feed__cover img")
                      ?.attributes["alt"] ??
                  "",
            ),
          )
          .toList(),
      fetch: (nextPage) => search(query, page: nextPage),
    );
  }
}
