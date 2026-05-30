import 'package:dio/dio.dart';
import 'package:html/dom.dart';
import 'package:html/parser.dart' as html;
import 'package:kyounime_scraper/core/interfaces/provider.dart';
import 'package:kyounime_scraper/core/models/anime.dart';
import 'package:kyounime_scraper/core/models/anime_episode.dart';
import 'package:kyounime_scraper/core/models/anime_item.dart';
import 'package:kyounime_scraper/core/models/anime_source.dart';
import 'package:kyounime_scraper/core/models/anime_status.dart';
import 'package:kyounime_scraper/core/models/anime_type.dart';
import 'package:kyounime_scraper/core/models/genre.dart';

class Otakudesu extends Provider
    implements
        SearchProvider,
        OngoingProvider,
        BatchProvider,
        DetailProvider,
        GenreListProvider,
        GenreProvider,
        EpisodeProvider {
  late final Dio _dio;

  Otakudesu(super.client) {
    _dio = client.createDio(
      baseUrl: "https://otakudesu.blog",
      headers: {
        "User-Agent":
            "Mozilla/5.0 (X11; Linux x86_64; rv:151.0) Gecko/20100101 Firefox/151.0",
      },
    );
  }

  DateTime? parseDate(String dateString) {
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

    String cleanString = dateString.replaceAll(',', '');
    List<String> parts = cleanString.split(' ');

    if (parts.length == 3) {
      String? monthNum = months[parts[0]];
      String day = parts[1];
      String year = parts[2];

      if (monthNum != null) {
        String formatted = "$year-$monthNum-$day";
        return DateTime.tryParse(formatted);
      }
    }
    return null;
  }

  @override
  AnimeSource get source => AnimeSource.otakudesu;

  final Map<String, _AnimePageData> _cache = {};

  @override
  List<Genre> genreList() {
    return [
      Genre(id: "/genres/action/", label: "Action"),
      Genre(id: "/genres/adventure/", label: "Adventure"),
      Genre(id: "/genres/comedy/", label: "Comedy"),
      Genre(id: "/genres/demons/", label: "Demons"),
      Genre(id: "/genres/drama/", label: "Drama"),
      Genre(id: "/genres/ecchi/", label: "Ecchi"),
      Genre(id: "/genres/fantasy/", label: "Fantasy"),
      Genre(id: "/genres/harem/", label: "Harem"),
      Genre(id: "/genres/historical/", label: "Historical"),
      Genre(id: "/genres/horror/", label: "Horror"),
      Genre(id: "/genres/game/", label: "Game"),
      Genre(id: "/genres/josei/", label: "Josei"),
      Genre(id: "/genres/magic/", label: "Magic"),
      Genre(id: "/genres/martial-arts/", label: "Martial Arts"),
      Genre(id: "/genres/mecha/", label: "Mecha"),
      Genre(id: "/genres/military/", label: "Military"),
      Genre(id: "/genres/music/", label: "Music"),
      Genre(id: "/genres/mystery/", label: "Mystery"),
      Genre(id: "/genres/psychological/", label: "Psychological"),
      Genre(id: "/genres/parody/", label: "Parody"),
      Genre(id: "/genres/police/", label: "Police"),
      Genre(id: "/genres/romance/", label: "Romance"),
      Genre(id: "/genres/samurai/", label: "Samurai"),
      Genre(id: "/genres/school/", label: "School"),
      Genre(id: "/genres/sci-fi/", label: "Sci-Fi"),
      Genre(id: "/genres/seinen/", label: "Seinen"),
      Genre(id: "/genres/shoujo-ai/", label: "Shoujo Ai"),
      Genre(id: "/genres/shoujo/", label: "Shoujo"),
      Genre(id: "/genres/shounen/", label: "Shounen"),
      Genre(id: "/genres/slice-of-life/", label: "Slice of Life"),
      Genre(id: "/genres/sports/", label: "Sports"),
      Genre(id: "/genres/space/", label: "Space"),
      Genre(id: "/genres/super-power/", label: "Super Power"),
      Genre(id: "/genres/supernatural/", label: "Supernatural"),
      Genre(id: "/genres/thriller/", label: "Thriller"),
      Genre(id: "/genres/vampire/", label: "Vampire"),
    ];
  }

  @override
  Future<List<AnimeItem>> genre(String id, {int page = 1}) async {
    final response = await _dio.get("${_dio.options.baseUrl}${id}page/$page/");

    final Document docs = html.parse(response.data);

    final elements = docs.querySelectorAll("div.col-anime-con");

    return elements.map((e) {
      final String url = e
          .querySelector(".col-anime-title a")!
          .attributes["href"]!;

      return AnimeItem(
        title: e.querySelector(".col-anime-title a")!.text,
        url: url,
        id: Uri.parse(
          url,
        ).pathSegments.lastWhere((element) => element.isNotEmpty),
        poster: e.querySelector(".col-anime-cover img")!.attributes["src"]!,
        source: AnimeSource.otakudesu,
        episode: e.querySelector(".col-anime-eps")?.text,
        studio: e.querySelector(".col-anime-studio")?.text,
        score: e.querySelector(".col-anime-rating")?.text,
        status: AnimeStatus.unknown,
        animeType: AnimeType.unknown,
        genre: e
            .querySelectorAll(".col-anime-genre a")
            .map((g) => g.text)
            .toList(),
      );
    }).toList();
  }

  Future<_AnimePageData> _getAnimePage(AnimeItem item) async {
    if (_cache.containsKey(item.url)) {
      return _cache[item.url]!;
    }

    final response = await _dio.get(item.url);

    final document = html.parse(response.data);

    final element = document.querySelector(".venser");

    if (element == null) {
      throw Exception("Anime detail not found");
    }

    String getField(String fieldName) {
      final pTags = element.querySelectorAll("p");

      for (final p in pTags) {
        final b = p.querySelector("b");

        if (b != null && b.text.trim() == fieldName) {
          return p.text.replaceFirst("${b.text}:", "").trim();
        }
      }

      return "";
    }

    String getSynopsis() {
      final synopsisDiv = element.querySelector("div.sinopc");

      if (synopsisDiv == null) return "";

      final paragraphs = synopsisDiv.querySelectorAll("p");

      return paragraphs.map((p) => p.text.trim()).join("\n\n");
    }

    List<String> getGenreList(String fieldName) {
      final pTags = element.querySelectorAll("p");
      for (final p in pTags) {
        final b = p.querySelector("b");
        if (b != null && b.text.trim() == fieldName) {
          return p.querySelectorAll("a").map((g) => g.text.trim()).toList();
        }
      }
      return [];
    }

    final genres = getGenreList("Genre");

    final episodeLists = element.querySelectorAll(".episodelist");

    List<Episode> episodes = [];

    if (episodeLists.length > 1) {
      episodes = episodeLists[1].querySelectorAll("ul li").map((el) {
        final anchor = el.querySelector("a");

        return Episode(
          title: anchor?.text.trim() ?? "",
          url: anchor?.attributes["href"] ?? "",
        );
      }).toList();
    }

    final anime = Anime(
      url: item.url,
      releaseDate: parseDate(getField("Tanggal Rilis")),
      title: getField("Judul"),
      poster: element.querySelector("img")?.attributes["src"] ?? "",
      source: source,
      synopsis: getSynopsis(),
      studio: getField("Studio"),
      day: getField("Hari"),
      status: AnimeStatus.fromString(getField("Status")),
      animeType: AnimeType.fromString(getField("Tipe")),
      genres: genres,
      score: double.tryParse(getField("Skor").replaceAll(",", ".")),
    );

    final animeEpisode = AnimeEpisode(currentPage: 1, items: episodes);

    final result = _AnimePageData(anime: anime, episode: animeEpisode);

    _cache[item.url] = result;

    return result;
  }

  @override
  Future<Anime> detail(AnimeItem item) async {
    final result = await _getAnimePage(item);

    return result.anime;
  }

  @override
  Future<AnimeEpisode> episode(String url, {int page = 0}) async {
    final item = AnimeItem(
      title: "",
      id: Uri.parse(url).pathSegments.lastWhere((e) => e.isNotEmpty),
      url: url,
      poster: "",
      source: source,
      status: AnimeStatus.unknown,
      animeType: AnimeType.unknown,
    );

    final result = await _getAnimePage(item);

    return result.episode;
  }

  @override
  Future<List<AnimeItem>> ongoing({int page = 1}) async {
    final response = await _dio.get("/ongoing-anime/page/$page/");
    final document = html.parse(response.data);
    final elements = document.querySelectorAll(".rapi .venz ul li .detpost");
    return elements.map((element) {
      final String url =
          element.querySelector(".thumb a")?.attributes["href"] ?? "";
      return AnimeItem(
        animeType: AnimeType.unknown,
        status: AnimeStatus.ongoing,
        poster:
            element.querySelector(".thumb a .thumbz img")?.attributes["src"] ??
            "",
        source: AnimeSource.otakudesu,
        title: element.querySelector("h2.jdlflm")?.text.trim() ?? "",
        url: url,
        id: Uri.parse(
          url,
        ).pathSegments.lastWhere((element) => element.isNotEmpty),
        episode: element.querySelector(".epz")?.text.trim(),
      );
    }).toList();
  }

  @override
  Future<List<AnimeItem>> batch({int page = 1}) async {
    final response = await _dio.get("/complete-anime/page/$page/");
    final document = html.parse(response.data);
    final elements = document.querySelectorAll(".rapi .venz ul li .detpost");
    return elements.map((element) {
      final String url =
          element.querySelector(".thumb a")?.attributes["href"] ?? "";
      return AnimeItem(
        animeType: AnimeType.unknown,
        status: AnimeStatus.completed,
        url: url,
        id: Uri.parse(
          url,
        ).pathSegments.lastWhere((element) => element.isNotEmpty),
        poster:
            element.querySelector(".thumb a .thumbz img")?.attributes["src"] ??
            "",
        episode: element.querySelector(".epz")?.text.trim(),
        title: element.querySelector("h2.jdlflm")?.text.trim() ?? "",
        score: element.querySelector(".epztipe")?.text.trim(),
        source: AnimeSource.otakudesu,
      );
    }).toList();
  }

  @override
  Future<List<AnimeItem>> search(String query, {int page = 1}) async {
    final response = await _dio.get(
      "/",
      queryParameters: {"s": query, "post_type": "anime"},
    );
    final document = html.parse(response.data);
    final elements = document.querySelectorAll("ul.chivsrc li");
    return elements.map((element) {
      final String url =
          element.querySelector("h2 a")?.attributes["href"] ?? "";
      return AnimeItem(
        animeType: AnimeType.unknown,
        status: AnimeStatus.unknown,
        url: url,
        id: Uri.parse(
          url,
        ).pathSegments.lastWhere((element) => element.isNotEmpty),
        poster: element.querySelector("img")?.attributes["src"] ?? "",
        source: AnimeSource.otakudesu,
        title: element.querySelector("h2 a")?.text.trim() ?? "",
      );
    }).toList();
  }
}

class _AnimePageData {
  final Anime anime;
  final AnimeEpisode episode;

  const _AnimePageData({required this.anime, required this.episode});
}
