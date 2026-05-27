import 'package:kyounime_scraper/core/models/anime_item.dart';
import 'package:kyounime_scraper/kyounime_scraper.dart';
import 'package:kyounime_scraper/providers/otakudesu.dart';

class ScraperRepository {
  final Otakudesu otakudesu;
  final Animein animein;

  const ScraperRepository({required this.animein, required this.otakudesu});

  Future<List<AnimeItem>> getOngoing() async => await otakudesu.ongoing();

  Future<List<AnimeItem>> getBatch() async => await otakudesu.batch();

  Future<List<AnimeItem>> getTrending() async => await animein.trending();
}
