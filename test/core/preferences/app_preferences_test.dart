import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/core/preferences/app_preferences.dart';
import 'package:kyounime/core/preferences/app_preferences_controller.dart';
import 'package:kyounime/core/preferences/app_preferences_repository.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('AppPreferences', () {
    test('uses dark theme when no value is stored', () {
      expect(
        AppPreferences.fromStorage(themeMode: null),
        AppPreferences.defaults,
      );
    });

    test('falls back to dark theme for unknown values', () {
      expect(
        AppPreferences.fromStorage(themeMode: 'sepia'),
        AppPreferences.defaults,
      );
    });

    test('parses and serializes supported theme modes', () {
      for (final mode in ThemeMode.values) {
        final preferences = AppPreferences.fromStorage(
          themeMode: switch (mode) {
            ThemeMode.system => 'system',
            ThemeMode.light => 'light',
            ThemeMode.dark => 'dark',
          },
        );

        expect(preferences.themeMode, mode);
        expect(preferences.storedThemeMode, switch (mode) {
          ThemeMode.system => 'system',
          ThemeMode.light => 'light',
          ThemeMode.dark => 'dark',
        });
      }
    });
  });

  group('AppPreferencesRepository', () {
    test('loads values from the application preference store', () async {
      final store = _MemoryPreferencesStore()..values['app.theme_mode'] = 'light';
      final repository = AppPreferencesRepository(store: store);

      expect((await repository.load()).themeMode, ThemeMode.light);
    });

    test('saves theme mode using a namespaced key', () async {
      final store = _MemoryPreferencesStore();
      final repository = AppPreferencesRepository(store: store);

      await repository.save(
        const AppPreferences(themeMode: ThemeMode.system),
      );

      expect(store.values['app.theme_mode'], 'system');
    });
  });

  test('controller restores and persists theme mode', () async {
    final store = _MemoryPreferencesStore()..values['app.theme_mode'] = 'light';
    final controller = AppPreferencesController(
      repository: AppPreferencesRepository(store: store),
    );

    await controller.initialize();
    expect(controller.preferences.value.themeMode, ThemeMode.light);

    await controller.setThemeMode(ThemeMode.system);

    expect(controller.preferences.value.themeMode, ThemeMode.system);
    expect(store.values['app.theme_mode'], 'system');
  });
}

final class _MemoryPreferencesStore implements AppPreferencesStore {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }
}
