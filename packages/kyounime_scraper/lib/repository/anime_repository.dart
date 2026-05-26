import 'package:kyounime_scraper/core/interfaces/provider.dart';
import 'package:kyounime_scraper/core/models/anime.dart';
import 'package:kyounime_scraper/core/models/anime_item.dart';
import 'package:kyounime_scraper/repository/provider_registry.dart';

class AnimeRepository {
  final ProviderRegistry registry;

  AnimeRepository(this.registry);

  Future<Anime> detail(AnimeItem anime) async {
    final provider = registry.get<DetailProvider>(anime.source);
    if (provider is DetailProvider) {
      return provider.detail(anime);
    } else {
      throw Error;
    }
  }
}
