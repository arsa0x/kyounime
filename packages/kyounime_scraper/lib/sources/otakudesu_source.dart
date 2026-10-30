import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:dio/dio.dart';
import 'package:html/dom.dart';
import 'package:html/parser.dart';
import 'package:kyounime_scraper/video_extractor_registry.dart';
import 'package:kyounime_scraper/models/video_source_model.dart';
import 'package:kyounime_scraper/models/video_stream_model.dart';
import 'package:kyounime_scraper/sources/_base.dart';
import 'package:kyounime_scraper/contracts/anime_contract.dart';
import 'package:kyounime_scraper/models/anime_model.dart';
import 'package:kyounime_scraper/models/pagination.dart';
import 'package:kyounime_scraper/models/source_kind.dart';
import 'package:kyounime_scraper/models/status_kind.dart';
import 'package:kyounime_scraper/models/type_kind.dart';

class OtakudesuSource extends AnimeSourceBase
    implements
        AnimeSearchContract,
        AnimeOngoingContract,
        AnimeCompletedContract,
        AnimeDetailContract,
        AnimeStreamContract {
  OtakudesuSource({required super.client, required super.baseUrl});

  @override
  AnimeSourceKind get source => AnimeSourceKind.otakudesu;

  @override
  VideoExtractorRegistry get extractors =>
      VideoExtractorRegistry(client: client);

  static const String _nonceAction = 'aa1208d27f29ca340c92c66d1926f13f';
  static const String _action = '2a3505c93b0035d3f455df82bf976b84';

  String get _ajaxUrl =>
      Uri.parse(baseUrl).resolve('/wp-admin/admin-ajax.php').toString();

  String get host => Uri.parse(baseUrl).host;

  DateTime? _parseDate(String value) {
    const months = {
      'Jan': '01',
      'Feb': '02',
      'Mar': '03',
      'Apr': '04',
      'May': '05',
      'Jun': '06',
      'Jul': '07',
      'Aug': '08',
      'Sep': '09',
      'Oct': '10',
      'Nov': '11',
      'Dec': '12',
    };

    final parts = value.replaceAll(',', '').split(' ');

    if (parts.length != 3) {
      return null;
    }

    final month = months[parts[0]];

    if (month == null) {
      return null;
    }

    return DateTime.tryParse("${parts[2]}-$month-${parts[1].padLeft(2, '0')}");
  }

  String _extractId(String url) {
    if (url.isEmpty) {
      return "";
    }

    final uri = Uri.tryParse(url);

    if (uri == null) {
      return "";
    }

    return uri.pathSegments.where((segment) => segment.isNotEmpty).lastOrNull ??
        "";
  }

  String _field(Element element, String fieldName) {
    final pTags = element.querySelectorAll("p");

    for (final p in pTags) {
      final b = p.querySelector("b");

      if (b != null && b.text.trim() == fieldName) {
        return p.text.replaceFirst("${b.text}:", "").trim();
      }
    }

    return "";
  }

  List<String> _genres(Element element) {
    final pTags = element.querySelectorAll("p");

    for (final p in pTags) {
      final b = p.querySelector("b");

      if (b != null && b.text.trim() == "Genre") {
        return p
            .querySelectorAll("a")
            .map((genre) => genre.text.trim())
            .toList();
      }
    }

    return const [];
  }

  String? _synopsis(Element element) {
    final synopsis = element.querySelector("div.sinopc");

    if (synopsis == null) {
      return null;
    }

    final paragraphs = synopsis.querySelectorAll("p");

    final value = paragraphs
        .map((p) => p.text.trim())
        .where((text) => text.isNotEmpty)
        .join("\n\n");

    return value.isEmpty ? null : value;
  }

  AnimeSummaryModel _parseSummary(Element element) {
    final url = element.querySelector(".thumb a")?.attributes["href"] ?? "";

    final title = element.querySelector("h2.jdlflm")?.text.trim() ?? "";

    final cover =
        element.querySelector(".thumb a .thumbz img")?.attributes["src"] ?? "";

    return AnimeSummaryModel(
      id: _extractId(url),
      title: title,
      source: source,
      poster: cover,
      animeType: null,
    );
  }

  @override
  Future<Pagination<AnimeSummaryModel>> ongoing({required int page}) async {
    try {
      final response = await get("/ongoing-anime/page/$page/");
      final document = parse(response.data);
      final elements = document.querySelectorAll(".rapi .venz ul li .detpost");
      final items = elements.map(_parseSummary).toList();

      final nextPage = document.querySelector("a.next.page-numbers");

      return Pagination<AnimeSummaryModel>(
        items: items,
        hasNext: nextPage != null,
        page: page,
        fetch: (nextPage) => ongoing(page: nextPage),
      );
    } on DioException catch (e) {
      throw Exception(e.message ?? "Network error");
    }
  }

  @override
  Future<Pagination<AnimeSummaryModel>> complete({required int page}) async {
    try {
      final response = await get("/complete-anime/page/$page/");
      final document = parse(response.data);
      final elements = document.querySelectorAll(".rapi .venz ul li .detpost");
      final items = elements.map(_parseSummary).toList();

      final nextPage = document.querySelector("a.next.page-numbers");

      return Pagination<AnimeSummaryModel>(
        items: items,
        hasNext: nextPage != null,
        page: page,
        fetch: (nextPage) => complete(page: nextPage),
      );
    } on DioException catch (e) {
      throw Exception(e.message ?? "Network error");
    }
  }

  @override
  Future<Pagination<AnimeSummaryModel>> search(
    String query, {
    int page = 1,
  }) async {
    try {
      final response = await get(
        "/",
        queryParameters: {"s": query, "post_type": "anime"},
      );

      final document = parse(response.data);
      final elements = document.querySelectorAll("ul.chivsrc li");
      final items = elements.map((element) {
        final url = element.querySelector("h2 a")?.attributes["href"] ?? "";

        return AnimeSummaryModel(
          id: _extractId(url),
          title: element.querySelector("h2 a")?.text.trim() ?? "",
          source: source,
          poster: element.querySelector("img")?.attributes["src"] ?? "",
          animeType: null,
        );
      }).toList();

      return Pagination<AnimeSummaryModel>(
        items: items,
        hasNext: false,
        page: page,
        fetch: null,
      );
    } on DioException catch (e) {
      throw Exception(e.message ?? "Network error");
    }
  }

  @override
  Future<AnimeDetailModel> detail(String id) async {
    try {
      final response = await get("/anime/$id/");
      final document = parse(response.data);
      final element = document.querySelector(".venser");

      if (element == null) {
        throw Exception("Anime detail not found");
      }

      final title = _field(element, "Judul");
      final releaseDate = _field(element, "Tanggal Rilis");
      final studio = _field(element, "Studio");
      final synopsis = _synopsis(element);
      final status = _field(element, "Status");
      final type = _field(element, "Tipe");
      final score = _field(element, "Skor");

      final episodeLists = element.querySelectorAll(".episodelist");
      final episodes = <AnimeEpisodeModel>[];

      if (episodeLists.length > 1) {
        final episodeElements = episodeLists[1].querySelectorAll("ul li");

        for (final episodeElement in episodeElements) {
          final anchor = episodeElement.querySelector("a");

          final episodeTitle = anchor?.text.trim() ?? "";

          final episodeUrl = anchor?.attributes["href"] ?? "";

          episodes.add(
            AnimeEpisodeModel(
              id: _extractId(episodeUrl),
              title: episodeTitle,
              thumbnail: null,
              duration: null,
              airedAt: null,
            ),
          );
        }
      }

      final episodePagination = Pagination<AnimeEpisodeModel>(
        items: episodes.reversed.toList(),
        hasNext: false,
        page: 1,
        fetch: null,
      );

      return AnimeDetailModel(
        id: id,
        title: title,
        source: source,
        alternativeTitle: null,
        studio: studio.isEmpty ? null : studio,
        synopsis: synopsis,
        poster: element.querySelector("img")?.attributes["src"],
        banner: null,
        rating: score.isEmpty ? null : score,
        year: releaseDate.isEmpty
            ? null
            : _parseDate(releaseDate)?.year.toString(),

        totalEpisode: episodes.isEmpty ? null : episodes.length,

        type: AnimeTypeKind.fromString(type),
        status: AnimeStatusKind.fromString(status),

        genres: _genres(element)
            .map(
              (genre) =>
                  AnimeGenreModel(id: genre, name: genre, source: source),
            )
            .toList(),

        episode: episodePagination,
      );
    } on DioException catch (e) {
      throw Exception(e.message ?? "Network error");
    }
  }

  String _getQuality(Element ul) {
    final classes = ul.classes;

    for (final quality in ["360p", "480p", "720p", "1080p"]) {
      if (classes.contains("m$quality")) {
        return quality;
      }
    }

    return "unknown";
  }

  @override
  Future<AnimeStreamModel> getStreamSources(String id) async {
    final episodeUrl = Uri.parse(baseUrl).resolve('/episode/$id/').toString();
    final response = await get('/episode/$id');
    final document = parse(response.data);

    final sources = <VideoSourceModel>[];
    for (final list in document.querySelectorAll('div.mirrorstream ul')) {
      final quality = _getQuality(list);

      for (final link in list.querySelectorAll('li a[data-content]')) {
        final content = link.attributes['data-content']?.trim() ?? '';
        if (content.isEmpty) continue;

        sources.add(
          VideoSourceModel(
            server: link.text.trim().isEmpty ? 'Server' : link.text.trim(),
            url: content,
            format: VideoStreamFormat.unknown,
            quality: VideoQuality.fromString(quality),
            extra: episodeUrl,
          ),
        );
      }
    }

    return AnimeStreamModel(
      title: document.querySelector('h1.posttl')?.text.trim() ?? '',
      source: source,
      sources: sources,
    );
  }

  String _decode(String encoded) => utf8.decode(base64.decode(encoded));

  @override
  Future<VideoStreamModel> resolveStream({
    required VideoSourceModel streamSource,
    dynamic extra,
  }) async {
    final extraUri = extra is String ? Uri.tryParse(extra) : null;
    final referer = extraUri != null && extraUri.hasAuthority
        ? extraUri.toString()
        : Uri.parse(baseUrl).resolve('/episode/$extra/').toString();
    final headers = {
      "Content-Type": "application/x-www-form-urlencoded; charset=UTF-8",
      "Host": host,
      "Origin": baseUrl,
      "Referer": referer,
      "User-Agent": "Mozilla/5.0 (Android 13; Mobile; rv:156.0) Gecko/156.0 Firefox/156.0",
    };

    final nonce = await client.post(
      _ajaxUrl,
      data: {"action": _nonceAction},
      options: Options(headers: headers),
    );

    final decoded = _decode(streamSource.url);
    final Map<String, dynamic> json = jsonDecode(decoded);

    final data = {...json, "action": _action, "nonce": nonce.data["data"]};

    final response = await client.post(
      _ajaxUrl,
      data: data,
      options: Options(headers: headers),
    );

    final result = parse(_decode(response.data["data"]))
        .querySelector("iframe")
        ?.attributes["src"];

    if (result == null) {
      throw Exception("Failed to resolve stream");
    }

    return extractors.extractStream(VideoSourceModel(url: result));
  }
}
