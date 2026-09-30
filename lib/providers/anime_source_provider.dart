import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:kyounime/content/domain/models/source_kind.dart';
import 'package:kyounime/providers/shared_preference_provider.dart';
import 'package:kyounime/storage/preferences/anime_source_preference.dart';

final animeSourcePreferencesProvider = Provider<AnimeSourcePreferences>(
  (ref) => AnimeSourcePreferences(ref.watch(sharedPrefsProvider)),
);

final animeSourceStateProvider =
    StateNotifierProvider<
      AnimeSourceNotifier,
      Map<HomeSectionCategory, AnimeSourceKind>
    >((ref) => AnimeSourceNotifier(ref.watch(animeSourcePreferencesProvider)));

class AnimeSourceNotifier
    extends StateNotifier<Map<HomeSectionCategory, AnimeSourceKind>> {
  AnimeSourceNotifier(this._prefs)
    : super({
        for (final category in HomeSectionCategory.values)
          category: _prefs.getSource(category),
      });
  final AnimeSourcePreferences _prefs;

  AnimeSourceKind getSource(HomeSectionCategory category) {
    return state[category] ?? AnimeSourceKind.values[0];
  }

  Future<void> setSource(
    HomeSectionCategory category,
    AnimeSourceKind source,
  ) async {
    state = {...state, category: source};

    await _prefs.setSource(category, source);
  }
}
