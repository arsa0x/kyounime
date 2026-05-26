import 'package:kyounime_scraper/core/interfaces/provider.dart';
import 'package:kyounime_scraper/core/models/anime_source.dart';

class ProviderRegistry {
  final List<Provider> providers;

  const ProviderRegistry({required this.providers});

  T? get<T>(AnimeSource source) {
    final provider = providers.firstWhere((p) => p.source == source);

    return provider as T;
  }
}
