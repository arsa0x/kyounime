import 'package:html/dom.dart';
import 'package:html/parser.dart';
import 'package:kyounime/data/sources/_base.dart';
import 'package:kyounime/domain/contracts/anime_contract.dart';
import 'package:kyounime/domain/models/anime_model.dart';
import 'package:kyounime/domain/models/pagination.dart';
import 'package:kyounime/domain/models/source_kind.dart';
import 'package:kyounime/domain/models/type_kind.dart';

class AlqanimeSource extends AnimeSourceBase
    implements
        AnimeTrendingContract,
        AnimeCompletedContract,
        AnimeOngoingContract,
        AnimeDetailContract {
  const AlqanimeSource({required super.client, required super.baseUrl});

  @override
  AnimeSourceKind get source => AnimeSourceKind.alqanime;

  String _extractId(String url) {
    final uri = Uri.tryParse(url);

    if (uri == null) {
      return "";
    }

    return uri.pathSegments.where((segment) => segment.isNotEmpty).lastOrNull ??
        "";
  }

  AnimeSummaryModel _parseSummary(Element element) => AnimeSummaryModel(
    poster: element.querySelector("div.limit img")?.attributes["src"] ?? "",
    title: element.attributes["title"] ?? "",
    id: _extractId(element.attributes["href"] ?? ""),
    source: source,
    animeType: AnimeTypeKind.fromString(
      element.querySelector("div.limit div.typez")?.text ?? "",
    ),
  );

  @override
  Future<AnimeDetailModel> detail(String id) {
    throw UnimplementedError();
  }

  @override
  Future<Pagination<AnimeSummaryModel>> trending({int page = 0}) async {
    final response = await get("/");
    final docs = parse(response.data);

    final items = docs
        .querySelectorAll(".listupd.popularslider article")
        .map((el) => _parseSummary(el.querySelector("div a")!))
        .toList();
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

    final items = docs
        .querySelectorAll(".listupd article")
        .map((el) => _parseSummary(el.querySelector("div a")!))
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

  @override
  Future<Pagination<AnimeSummaryModel>> ongoing({required int page}) async {
    final response = await get("/page/$page");
    final docs = parse(response.data);

    final items = docs
        .querySelectorAll(".bixbox.latestdark .listupd article")
        .map((el) => _parseSummary(el.querySelector("div a")!))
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
