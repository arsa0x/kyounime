import 'package:html/parser.dart';
import 'package:kyounime/content/domain/contracts/anime_contract.dart';
import 'package:kyounime/content/domain/models/anime_model.dart';
import 'package:kyounime/content/domain/models/pagination.dart';
import 'package:kyounime/content/domain/models/source_kind.dart';
import 'package:kyounime/content/domain/models/type_kind.dart';
import 'package:kyounime/content/sources/_base.dart';

class MynimekuSource extends AnimeSourceBase implements OngoingAnimeContract {
  const MynimekuSource({required super.client, required super.baseUrl});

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
