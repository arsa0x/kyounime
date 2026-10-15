import 'package:html/parser.dart';
import 'package:kyounime_scraper/sources/_base.dart';
import 'package:kyounime_scraper/contracts/anime_contract.dart';
import 'package:kyounime_scraper/models/anime_model.dart';
import 'package:kyounime_scraper/models/pagination.dart';
import 'package:kyounime_scraper/models/source_kind.dart';
import 'package:kyounime_scraper/models/type_kind.dart';
import 'package:kyounime_scraper/video_extractor_registry.dart';

class NekopoiSource extends AnimeSourceBase implements AnimeOngoingContract {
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
      hasNext: true,
      items: items,
      page: page,
      // fetch: (page) {
      // to do
      // },
    );
  }
}
