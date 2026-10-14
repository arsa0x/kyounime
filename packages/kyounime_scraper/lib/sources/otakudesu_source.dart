import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:dio/dio.dart';
import 'package:html/dom.dart';
import 'package:html/parser.dart';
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

  static const String _nonceAction = 'aa1208d27f29ca340c92c66d1926f13f';
  static const String _embedAction = '2a3505c93b0035d3f455df82bf976b84';

  final Map<String, _OtakudesuAjaxActions> _actionsByReferer = {};

  static const String _userAgent =
      'Mozilla/5.0 (X11; Linux x86_64; rv:128.0) Gecko/20100101 Firefox/128.0';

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

      return Pagination<AnimeSummaryModel>(
        items: items,
        hasNext: items.isNotEmpty,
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

      return Pagination<AnimeSummaryModel>(
        items: items,
        hasNext: items.isNotEmpty,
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
        items: episodes,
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

  Map<String, dynamic> _decodeContent(String content) {
    final decoded = jsonDecode(_decodeBase64(content));

    if (decoded is! Map) {
      throw const FormatException('Mirror token must be a JSON object');
    }

    return decoded.map((key, value) => MapEntry(key.toString(), value));
  }

  String _decodeBase64(String value) {
    final normalized = value
        .replaceAll(RegExp(r'\s+'), '')
        .replaceAll('-', '+')
        .replaceAll('_', '/');
    final padded = normalized.padRight((normalized.length + 3) ~/ 4 * 4, '=');
    return utf8.decode(base64.decode(padded));
  }

  _OtakudesuAjaxActions _extractAjaxActions(Document document) {
    final actions = <String>[];
    final actionPattern = RegExp(r"""action\s*:\s*["']([^"']+)["']""");

    for (final script in document.querySelectorAll('script')) {
      final scriptText = script.text;
      final hasActionObject = RegExp(r'\{\s*action\s*:').hasMatch(scriptText);
      if (!scriptText.contains('action') ||
          (!scriptText.contains('nonce') && !hasActionObject)) {
        continue;
      }

      for (final match in actionPattern.allMatches(scriptText)) {
        final action = match.group(1);
        if (action != null && action.isNotEmpty && !actions.contains(action)) {
          actions.add(action);
        }
      }

      if (actions.length >= 2) break;
    }

    return _OtakudesuAjaxActions(
      nonce: actions.isNotEmpty ? actions.first : _nonceAction,
      stream: actions.length > 1 ? actions[1] : _embedAction,
    );
  }

  Future<_OtakudesuAjaxActions> _getAjaxActions(String referer) async {
    final cached = _actionsByReferer[referer];
    if (cached != null) return cached;

    final response = await client.get<dynamic>(
      referer,
      options: Options(
        responseType: ResponseType.plain,
        headers: {
          'User-Agent': _userAgent,
          'Accept':
              'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        },
      ),
    );
    final actions = _extractAjaxActions(parse(response.data.toString()));

    if (_actionsByReferer.length >= 32) {
      _actionsByReferer.clear();
    }
    _actionsByReferer[referer] = actions;
    return actions;
  }

  Future<dynamic> _post(
    Map<String, dynamic> params, {
    required String referer,
  }) async {
    final baseUri = Uri.parse(baseUrl);
    late final Response<dynamic> response;
    try {
      response = await client.post<dynamic>(
        baseUri.resolve('/wp-admin/admin-ajax.php').toString(),
        data: params.map((key, value) => MapEntry(key, value.toString())),
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          headers: {
            'Accept': 'application/json, text/javascript, */*; q=0.01',
            'User-Agent': _userAgent,
            'X-Requested-With': 'XMLHttpRequest',
            'Origin': baseUri.origin,
            'Referer': referer,
          },
        ),
      );
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      final body = error.response?.data?.toString();
      final detail = body == null || body.isEmpty
          ? ''
          : ': ${body.substring(0, body.length > 180 ? 180 : body.length)}';
      throw FormatException(
        'Otakudesu AJAX request failed${status == null ? '' : ' (HTTP $status)'}$detail',
      );
    }

    dynamic body = response.data;
    if (body is String) {
      try {
        body = jsonDecode(body);
      } on FormatException {
        return body.trim();
      }
    }

    if (body is Map) {
      if (!body.containsKey('data')) {
        throw const FormatException('AJAX response has no data field');
      }
      return body['data'];
    }

    throw const FormatException('Unexpected AJAX response format');
  }

  Future<String> _getNonce(String action, {required String referer}) async {
    final result = await _post({'action': action}, referer: referer);

    if (result is! String || result.trim().isEmpty || result == '0') {
      throw const FormatException('Otakudesu did not return a valid nonce');
    }

    return result.trim();
  }

  Future<ResolvedAnimeStreamModel> _getUrlStream(
    AnimeVideoSourceModel streamSource,
  ) async {
    final referer = streamSource.referer ?? baseUrl;
    final actions = await _getAjaxActions(referer);
    final token = _decodeContent(streamSource.url);
    final nonce = await _getNonce(actions.nonce, referer: referer);

    final result = await _post({
      ...token,
      'nonce': nonce,
      'action': actions.stream,
    }, referer: referer);

    if (result is! String || result.trim().isEmpty || result == '0') {
      throw const FormatException('Otakudesu did not return an embed payload');
    }

    final embedHtml = _decodeBase64(result);
    final embedDocument = parse(embedHtml);
    final directMedia = _extractDirectMedia(embedDocument, embedHtml);

    if (directMedia != null) {
      return _resolvePlayableUrl(
        Uri.parse(referer).resolve(directMedia).toString(),
        referer: referer,
      );
    }

    final iframeSrc = embedDocument
        .querySelector('iframe[src]')
        ?.attributes['src']
        ?.trim();

    if (iframeSrc == null || iframeSrc.isEmpty) {
      throw const FormatException(
        'Mirror response did not contain an iframe or media URL',
      );
    }

    return _resolvePlayableUrl(
      Uri.parse(referer).resolve(iframeSrc).toString(),
      referer: referer,
    );
  }

  bool _hasMediaExtension(Uri uri) => const {
    '.m3u8',
    '.mp4',
    '.m4v',
    '.mpd',
    '.webm',
  }.any(uri.path.toLowerCase().endsWith);

  bool _isDirectMedia(Uri uri) =>
      (uri.scheme == 'http' || uri.scheme == 'https') &&
      _hasMediaExtension(uri);

  String? _extractDirectMedia(Document document, String html) {
    String? playable(String? candidate) {
      if (candidate == null || candidate.trim().isEmpty) return null;
      final normalized = candidate
          .trim()
          .replaceAll(r'\/', '/')
          .replaceAll('&amp;', '&');
      final uri = Uri.tryParse(normalized);
      return uri != null &&
              (_isDirectMedia(uri) ||
                  (uri.scheme.isEmpty && _hasMediaExtension(uri)))
          ? normalized
          : null;
    }

    final elementUrl =
        document.querySelector('video source[src]')?.attributes['src'] ??
        document.querySelector('video[src]')?.attributes['src'] ??
        document.querySelector('source[src]')?.attributes['src'] ??
        document
            .querySelector('meta[property="og:video"]')
            ?.attributes['content'];

    final fromElement = playable(elementUrl);
    if (fromElement != null) return fromElement;

    final normalizedHtml = html.replaceAll(r'\/', '/');
    final patterns = [
      RegExp(
        r"""["'](?:file|src)["']\s*:\s*["']([^"']+)["']""",
        caseSensitive: false,
      ),
      RegExp(
        r"""(?:file|src)\s*[:=]\s*["']([^"']+)["']""",
        caseSensitive: false,
      ),
    ];

    for (final pattern in patterns) {
      for (final match in pattern.allMatches(normalizedHtml)) {
        final candidate = playable(match.group(1));
        if (candidate != null) return candidate;
      }
    }

    return null;
  }

  Future<ResolvedAnimeStreamModel> _resolvePlayableUrl(
    String url, {
    required String referer,
    int depth = 0,
    Set<String>? visited,
  }) async {
    final uri = Uri.tryParse(url);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      throw const FormatException('Mirror returned an invalid URL');
    }

    if (_isDirectMedia(uri)) {
      return ResolvedAnimeStreamModel(
        url: uri.toString(),
        headers: {'Referer': referer},
      );
    }

    final seen = visited ?? <String>{};
    if (depth >= 3 || !seen.add(uri.toString())) {
      throw const FormatException(
        'Too many redirects while resolving the mirror',
      );
    }

    late final Response<dynamic> response;
    try {
      response = await client.get<dynamic>(
        uri.toString(),
        options: Options(
          responseType: ResponseType.plain,
          headers: {
            'Accept': 'text/html,application/xhtml+xml,application/json;q=0.9,*/*;q=0.8',
            'User-Agent': _userAgent,
            'Referer': referer,
            'Origin': Uri.parse(referer).origin,
          },
        ),
      );
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      throw FormatException(
        'Mirror page request failed${status == null ? '' : ' (HTTP $status)'}. '
        'The mirror may require a different referer or may be blocking the request.',
      );
    }

    final html = response.data?.toString() ?? '';
    final document = parse(html);
    final mediaUrl = _extractDirectMedia(document, html);

    if (mediaUrl != null) {
      final resolved = uri.resolve(mediaUrl).toString();
      final mediaUri = Uri.tryParse(resolved);
      if (mediaUri != null && _isDirectMedia(mediaUri)) {
        return ResolvedAnimeStreamModel(
          url: mediaUri.toString(),
          headers: {'Referer': uri.toString()},
        );
      }
    }

    final iframeSrc = document
        .querySelector('iframe[src]')
        ?.attributes['src']
        ?.trim();

    if (iframeSrc != null && iframeSrc.isNotEmpty) {
      return _resolvePlayableUrl(
        uri.resolve(iframeSrc).toString(),
        referer: uri.toString(),
        depth: depth + 1,
        visited: seen,
      );
    }

    throw const FormatException(
      'This mirror did not expose a direct playable media URL. Try another server.',
    );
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
    final actions = _extractAjaxActions(document);

    if (_actionsByReferer.length >= 32) {
      _actionsByReferer.clear();
    }
    _actionsByReferer[episodeUrl] = actions;

    final sources = <AnimeVideoSourceModel>[];
    for (final list in document.querySelectorAll('div.mirrorstream ul')) {
      final quality = _getQuality(list);

      for (final link in list.querySelectorAll('li a[data-content]')) {
        final content = link.attributes['data-content']?.trim() ?? '';
        if (content.isEmpty) continue;

        sources.add(
          AnimeVideoSourceModel(
            server: link.text.trim().isEmpty ? 'Server' : link.text.trim(),
            url: content,
            format: AnimeVideoFormat.unknown,
            quality: quality,
            referer: episodeUrl,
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

  @override
  Future<ResolvedAnimeStreamModel> resolveStream(
    AnimeVideoSourceModel streamSource,
  ) {
    return _getUrlStream(streamSource);
  }
}

class _OtakudesuAjaxActions {
  const _OtakudesuAjaxActions({required this.nonce, required this.stream});

  final String nonce;
  final String stream;
}
