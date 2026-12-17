import 'package:kyounime/core/extensions/extension_service.dart';

import 'app_preferences.dart';

const _themeModeKey = 'app.theme_mode';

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
    final themeMode = await _store.read(_themeModeKey);
    return AppPreferences.fromStorage(themeMode: themeMode);
  }

  Future<void> save(AppPreferences preferences) {
    return _store.write(_themeModeKey, preferences.storedThemeMode);
  }
}
