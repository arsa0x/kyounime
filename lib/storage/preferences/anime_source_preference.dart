import 'package:kyounime/content/domain/models/source_kind.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum HomeSectionCategory { trending, ongoing, complete }

class AnimeSourcePreferences {
  const AnimeSourcePreferences(this.prefs);

  final SharedPreferences prefs;

  String _sourceKey(HomeSectionCategory category) {
    return 'home_${category.name}_section';
  }

  AnimeSourceKind getSource(HomeSectionCategory category) {
    final val = prefs.getString(_sourceKey(category));
    return AnimeSourceKind.values.firstWhere(
      (s) => s.name == val,
      orElse: () => AnimeSourceKind.values[0],
    );
  }

  Future<void> setSource(HomeSectionCategory category, AnimeSourceKind source) {
    return prefs.setString(_sourceKey(category), source.name);
  }
}
