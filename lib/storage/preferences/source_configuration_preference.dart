import 'package:kyounime_scraper/kyounime_anime.dart';
import 'package:shared_preferences/shared_preferences.dart';

const defaultSourceBaseUrls = <AnimeSourceKind, String>{
  AnimeSourceKind.otakudesu: 'https://otakudesu.blog',
  AnimeSourceKind.alqanime: 'https://alqanime.net',
  AnimeSourceKind.animein: 'https://animeinweb.com/api/proxy/3/2',
  AnimeSourceKind.mynimeku: 'https://www.mynimeku.com',
  AnimeSourceKind.nekopoi: 'https://nekopoi.care',
};

class SourceConfigurationPreferences {
  const SourceConfigurationPreferences(this.prefs);

  final SharedPreferences prefs;

  String _baseUrlKey(AnimeSourceKind source) => 'source_base_url_${source.name}';

  String getBaseUrl(AnimeSourceKind source) =>
      prefs.getString(_baseUrlKey(source)) ?? defaultSourceBaseUrls[source]!;

  Future<void> setBaseUrl(AnimeSourceKind source, String baseUrl) =>
      prefs.setString(_baseUrlKey(source), baseUrl);

  AnimeSourceKind getPreferredSource() {
    final value = prefs.getString('preferred_anime_source');
    return AnimeSourceKind.values.firstWhere(
      (source) => source.name == value,
      orElse: () => AnimeSourceKind.otakudesu,
    );
  }

  Future<void> setPreferredSource(AnimeSourceKind source) =>
      prefs.setString('preferred_anime_source', source.name);
}
