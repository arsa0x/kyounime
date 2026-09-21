import 'package:dio/dio.dart';
import 'package:html/parser.dart';
import 'package:kyounime/core/contracts/anime_contract.dart';
import 'package:kyounime/core/models/anime.dart';
import 'package:kyounime/core/models/source_kind.dart';
import 'package:kyounime/core/utils/pagination.dart';

class NekopoiSource implements AnimeContract, OngoingAnimeContract {
  final Dio client;
  const NekopoiSource(this.client);

  @override
  AnimeSourceKind get source => AnimeSourceKind.nekopoi;

  String _extractUrlFromStyle(String style) {
    final RegExp regex = RegExp(r"""url\(['"'""]?([^'")]+)['"'""]?\)""");
    final match = regex.firstMatch(style);
    return match != null ? match.group(1) ?? '' : '';
  }

  @override
  Future<Pagination<AnimeSummary>> ongoing({int page = 1}) async {
    final response = await client.get("/category/hentai/page/$page/");
    final docs = parse(response.data);

    final items = docs
        .querySelectorAll(".nk-search-results ul li a")
        .map(
          (el) => AnimeSummary(
            id: el.attributes["href"] ?? "",
            title: el.querySelector("div.nk-search-info h2")?.text ?? "",
            cover: _extractUrlFromStyle(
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
