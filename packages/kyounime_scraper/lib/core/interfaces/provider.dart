import 'package:kyounime_scraper/core/client/client.dart';
import 'package:kyounime_scraper/core/models/anime.dart';
import 'package:kyounime_scraper/core/models/anime_episode.dart';
import 'package:kyounime_scraper/core/models/anime_item.dart';
import 'package:kyounime_scraper/core/models/anime_source.dart';
import 'package:kyounime_scraper/core/models/anime_stream.dart';
import 'package:kyounime_scraper/core/models/genre.dart';

abstract class Provider {
  final Client client;
  const Provider(this.client);

  AnimeSource get source;
}

abstract class OngoingProvider {
  Future<List<AnimeItem>> ongoing({int page});
}

abstract class BatchProvider {
  Future<List<AnimeItem>> batch({int page});
}

abstract class SearchProvider {
  Future<List<AnimeItem>> search(String query, {int page});
}

abstract class DetailProvider {
  Future<Anime> detail(AnimeItem item);
}

abstract class EpisodeProvider {
  Future<AnimeEpisode> episode(String url, {int page});
}

abstract class TrendingProvider {
  Future<List<AnimeItem>> trending();
}

abstract class StreamProvider {
  Future<AnimeStream> stream(Episode episode);
}

abstract class GenreListProvider {
  List<Genre> genreList();
}

abstract class GenreProvider {
  Future<List<AnimeItem>> genre(String id, {int page});
}
