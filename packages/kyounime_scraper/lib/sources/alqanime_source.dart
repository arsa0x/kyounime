import 'package:html/dom.dart';
import 'package:html/parser.dart';
import 'package:kyounime_scraper/sources/_base.dart';
import 'package:kyounime_scraper/contracts/anime_contract.dart';
import 'package:kyounime_scraper/models/anime_model.dart';
import 'package:kyounime_scraper/models/pagination.dart';
import 'package:kyounime_scraper/models/source_kind.dart';
import 'package:kyounime_scraper/models/status_kind.dart';
import 'package:kyounime_scraper/models/type_kind.dart';
import 'package:kyounime_scraper/video_extractor_registry.dart';

class AlqanimeSource extends AnimeSourceBase
    implements
        AnimeTrendingContract,
        AnimeCompletedContract,
        AnimeSearchContract,
        AnimeOngoingContract,
        AnimeDetailContract {
  const AlqanimeSource({required super.client, required super.baseUrl});

  @override
  AnimeSourceKind get source => AnimeSourceKind.alqanime;

  @override
  VideoExtractorRegistry get extractors =>
      VideoExtractorRegistry(client: client);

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

  String _getInfoContent(Document doc, String fieldName) {
    final target = doc.querySelectorAll("div.spe span").firstWhere((span) {
      final bText = span.querySelector("b")?.text.trim();
      return bText == fieldName || bText == "$fieldName:";
    }, orElse: () => Element.tag('span'));

    final bElement = target.querySelector("b");
    if (bElement == null) return "";

    final bField = bElement.text;

    return target.text.replaceFirst(bField, "").replaceFirst(":", "").trim();
  }

  /// TO DO
  Pagination<AnimeEpisodeModel> _getEpisode(Document docs) {
    final result = <AnimeEpisodeModel>[];
    return Pagination(hasNext: false, items: result, page: 0);
  }

  List<AnimeGenreModel> _getGenres(Document docs) => docs
      .querySelectorAll(".genxed a")
      .map(
        (g) => AnimeGenreModel(
          id: _extractId(g.attributes["href"] ?? ""),
          name: g.text,
          source: source,
        ),
      )
      .toList();

  @override
  Future<AnimeDetailModel> detail(String id) async {
    final response = await get("/$id/");
    final docs = parse(response.data);

    return AnimeDetailModel(
      source: source,
      id: id,
      title:
          docs.querySelector("div.ime img")?.attributes["alt"] ??
          docs.querySelector("h1.entry-title")?.text ??
          "",
      status: AnimeStatusKind.fromString(_getInfoContent(docs, "Status")),
      studio: _getInfoContent(docs, "Studio"),
      type: AnimeTypeKind.fromString(_getInfoContent(docs, "Tipe")),
      // totalEpisode: int.parse(_getInfoContent(docs, "Episode")),
      year: _getInfoContent(docs, "Musim"),
      banner: docs.querySelector("div.ime img")?.attributes["data-src"],
      poster: docs.querySelector("img.wp-post-image")?.attributes["src"],
      rating: docs.querySelector("div.rating strong")?.text,
      genres: _getGenres(docs),
      synopsis: docs.querySelector(" .entry-content p")?.text,
      episode: _getEpisode(docs),
    );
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

    final hasNext = docs.querySelector(".page-numbers.last") != null;

    return Pagination(
      hasNext: hasNext,
      items: items,
      page: page,
      fetch: (nextPage) => complete(page: nextPage),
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
    final hasNext = docs.querySelector(".page-numbers.last") != null;

    return Pagination(
      hasNext: hasNext,
      items: items,
      page: page,
      fetch: (nextPage) => ongoing(page: nextPage),
    );
  }

  @override
  Future<Pagination<AnimeSummaryModel>> search(
    String query, {
    int page = 1,
  }) async {
    final response = await get(
      "/page/$page/?s=${Uri.encodeQueryComponent(query)}",
    );
    final docs = parse(response.data);

    final nextPage = docs.querySelector(".pagination a.next.page-numbers");

    final items = docs
        .querySelectorAll(".listupd article.bs")
        .map((el) => _parseSummary(el.querySelector("div a")!))
        .toList();

    return Pagination(
      hasNext: nextPage != null,
      items: items,
      page: page,
      fetch: (nextPage) => search(query, page: nextPage),
    );
  }
}
