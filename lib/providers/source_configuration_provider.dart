import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:kyounime/providers/shared_preference_provider.dart';
import 'package:kyounime/storage/preferences/source_configuration_preference.dart';
import 'package:kyounime_scraper/kyounime_anime.dart';

final sourceConfigurationPreferencesProvider =
    Provider<SourceConfigurationPreferences>(
      (ref) => SourceConfigurationPreferences(ref.watch(sharedPrefsProvider)),
    );

final sourceBaseUrlProvider =
    StateNotifierProvider<SourceBaseUrlNotifier, Map<AnimeSourceKind, String>>(
      (ref) => SourceBaseUrlNotifier(
        ref.watch(sourceConfigurationPreferencesProvider),
      ),
    );

class SourceBaseUrlNotifier
    extends StateNotifier<Map<AnimeSourceKind, String>> {
  SourceBaseUrlNotifier(this._preferences)
    : super({
        for (final source in AnimeSourceKind.values)
          source: _preferences.getBaseUrl(source),
      });

  final SourceConfigurationPreferences _preferences;

  Future<void> setBaseUrl(AnimeSourceKind source, String baseUrl) async {
    state = {...state, source: baseUrl};
    await _preferences.setBaseUrl(source, baseUrl);
  }
}

final preferredAnimeSourceProvider =
    StateNotifierProvider<PreferredAnimeSourceNotifier, AnimeSourceKind>(
      (ref) => PreferredAnimeSourceNotifier(
        ref.watch(sourceConfigurationPreferencesProvider),
      ),
    );

class PreferredAnimeSourceNotifier extends StateNotifier<AnimeSourceKind> {
  PreferredAnimeSourceNotifier(this._preferences)
    : super(_preferences.getPreferredSource());

  final SourceConfigurationPreferences _preferences;

  Future<void> setSource(AnimeSourceKind source) async {
    state = source;
    await _preferences.setPreferredSource(source);
  }
}
