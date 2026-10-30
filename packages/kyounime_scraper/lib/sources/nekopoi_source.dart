import 'package:html/dom.dart';
import 'package:html/parser.dart';
import 'package:kyounime_scraper/sources/_base.dart';
import 'package:kyounime_scraper/contracts/anime_contract.dart';
import 'package:kyounime_scraper/models/anime_model.dart';
import 'package:kyounime_scraper/models/pagination.dart';
import 'package:kyounime_scraper/models/source_kind.dart';
import 'package:kyounime_scraper/models/type_kind.dart';
import 'package:kyounime_scraper/video_extractor_registry.dart';

class NekopoiSource extends AnimeSourceBase
    implements AnimeOngoingContract, AnimeSearchContract {
  const NekopoiSource({required super.client, required super.baseUrl});

  @override
  AnimeSourceKind get source => AnimeSourceKind.nekopoi;

  @override
  VideoExtractorRegistry get extractors =>
      VideoExtractorRegistry(client: client);

  String _extractUrlFromStyle(String style) {
    final RegExp regex = RegExp(r"""url\(['"'""]?([^'")]+)['"'""]?\)""");
    final match = regex.firstMatch(style);
    return match != null ? match.group(1) ?? '' : '';
  }

  @override
  Future<Pagination<AnimeSummaryModel>> ongoing({int page = 1}) async {
    final response = await get("/category/hentai/page/$page/");
    final docs = parse(response.data);

    final nextPage = docs.querySelector("a.next.page-numbers");

    final items = docs
        .querySelectorAll(".nk-search-results ul li a")
        .map(
          (el) => AnimeSummaryModel(
            id: el.attributes["href"] ?? "",
            title: el.querySelector("div.nk-search-info h2")?.text ?? "",
            poster: _extractUrlFromStyle(
              el.querySelector("div")?.attributes["style"] ?? "",
            ),
            animeType: AnimeTypeKind.hentai,
            source: source,
          ),
        )
        .toList();

    return Pagination(
      hasNext: nextPage != null,
      items: items,
      page: page,
      fetch: (nextPage) => ongoing(page: nextPage),
    );
  }

  String? _getPoster(Element el) {
    String? styleValue = el.attributes['style'];

    if (styleValue != null) {
      RegExp regExp = RegExp(r"url\(['']?(.*?)['']?\)");
      Match? match = regExp.firstMatch(styleValue);

      if (match != null && match.groupCount >= 1) {
        return match.group(1);
      }
    }
    return null;
  }

  @override
  Future<Pagination<AnimeSummaryModel>> search(
    String query, {
    int page = 1,
  }) async {
    final response = await get("/search/$query/page/$page/");
    final docs = parse(response.data);

    final nextPage = docs.querySelector("a.next.page-numbers");

    return Pagination(
      hasNext: nextPage != null,
      page: page,
      items: docs
          .querySelectorAll(".nk-search-results ul li")
          .map(
            (el) => AnimeSummaryModel(
              id: el.querySelector("a")?.attributes["href"] ?? "",
              source: source,
              poster: _getPoster(el.querySelector(".nk-search-thumb")!) ?? "",
              title: el.querySelector(".nk-search-info h2")?.text ?? "",
            ),
          )
          .toList(),
      fetch: (nextPage) => search(query, page: nextPage),
    );
  }
}
