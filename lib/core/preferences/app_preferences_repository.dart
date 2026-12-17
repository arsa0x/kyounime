import 'package:kyounime/core/extensions/extension_service.dart';

import 'app_preferences.dart';

const _themeModeKey = 'app.theme_mode';
const _playbackSpeedKey = 'player.playback_speed';
const _readerPageSpacingKey = 'reader.page_spacing';

/// Storage boundary for application preferences.
abstract interface class AppPreferencesStore {
  Future<String?> read(String key);

  Future<void> write(String key, String value);
}

/// Stores preferences in the existing Rust-backed key-value persistence.
final class ExtensionServiceAppPreferencesStore
    implements AppPreferencesStore {
  const ExtensionServiceAppPreferencesStore(this._service);

  final ExtensionService _service;

  @override
  Future<String?> read(String key) => _service.getPreference(key);

  @override
  Future<void> write(String key, String value) =>
      _service.setPreference(key, value);
}

/// Loads and saves the typed application preference model.
final class AppPreferencesRepository {
  AppPreferencesRepository({AppPreferencesStore? store})
    : _store =
          store ?? ExtensionServiceAppPreferencesStore(ExtensionService.instance);

  final AppPreferencesStore _store;

  Future<AppPreferences> load() async {
    final values = await Future.wait([
      _store.read(_themeModeKey),
      _store.read(_playbackSpeedKey),
      _store.read(_readerPageSpacingKey),
    ]);
    return AppPreferences.fromStorage(
      themeMode: values[0],
      playbackSpeed: values[1],
      readerPageSpacing: values[2],
    );
  }

  Future<void> save(AppPreferences preferences) async {
    await _store.write(_themeModeKey, preferences.storedThemeMode);
    await _store.write(_playbackSpeedKey, preferences.storedPlaybackSpeed);
    await _store.write(
      _readerPageSpacingKey,
      preferences.readerPageSpacing.storageValue,
    );
  }
}
