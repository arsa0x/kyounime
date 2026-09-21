import 'package:dio/dio.dart';
import 'package:html/parser.dart';
import 'package:kyounime/core/contracts/anime_contract.dart';
import 'package:kyounime/core/models/anime.dart';
import 'package:kyounime/core/models/source_kind.dart';
import 'package:kyounime/core/utils/pagination.dart';

class MynimekuSource implements AnimeContract, OngoingAnimeContract {
  final Dio client;
  const MynimekuSource(this.client);

  @override
  AnimeSourceKind get source => AnimeSourceKind.mynimeku;

  @override
  Future<Pagination<AnimeSummary>> ongoing({int page = 1}) async {
    final response = await client.get("/latest-series/page/$page/");
    final docs = parse(response.data);

    final items = docs
        .querySelectorAll(".mynimeku-update-feed__list article")
        .map((el) {
          return AnimeSummary(
            id: el.querySelector("a")?.attributes["href"] ?? "",
            title:
                el
                    .querySelector("div a.mynimeku-update-feed__series-title")
                    ?.text
                    .trim() ??
                "",
            cover: el.querySelector("a img")?.attributes["src"] ?? "",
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
      hasNext: true,
      items: items,
      page: page,
      //  fetch: (page) {
      // to do
      //  },
    );
  }
}
