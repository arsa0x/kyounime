import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/core/preferences/app_preferences.dart';
import 'package:kyounime/core/preferences/app_preferences_controller.dart';
import 'package:kyounime/core/preferences/app_preferences_repository.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('AppPreferences', () {
    test('uses defaults when no values are stored', () {
      expect(
        AppPreferences.fromStorage(themeMode: null),
        AppPreferences.defaults,
      );
    });

    test('falls back to defaults for unknown values', () {
      final preferences = AppPreferences.fromStorage(
        themeMode: 'sepia',
        playbackSpeed: '3.0',
        readerPageSpacing: 'huge',
      );

      expect(preferences, AppPreferences.defaults);
    });

    test('parses and serializes supported theme modes', () {
      for (final mode in ThemeMode.values) {
        final stored = switch (mode) {
          ThemeMode.system => 'system',
          ThemeMode.light => 'light',
          ThemeMode.dark => 'dark',
        };
        final preferences = AppPreferences.fromStorage(
          themeMode: stored,
        );

        expect(preferences.themeMode, mode);
        expect(preferences.storedThemeMode, stored);
      }
    });

    test('parses supported playback speeds and reader spacing', () {
      final preferences = AppPreferences.fromStorage(
        themeMode: 'dark',
        playbackSpeed: '1.5',
        readerPageSpacing: 'relaxed',
      );

      expect(preferences.playbackSpeed, 1.5);
      expect(preferences.readerPageSpacing, ReaderPageSpacing.relaxed);
    });
  });

  group('AppPreferencesRepository', () {
    test('loads values from the application preference store', () async {
      final store = _MemoryPreferencesStore()
        ..values['app.theme_mode'] = 'light'
        ..values['player.playback_speed'] = '1.25'
        ..values['reader.page_spacing'] = 'compact';
      final repository = AppPreferencesRepository(store: store);

      final preferences = await repository.load();

      expect(preferences.themeMode, ThemeMode.light);
      expect(preferences.playbackSpeed, 1.25);
      expect(preferences.readerPageSpacing, ReaderPageSpacing.compact);
    });

    test('saves all preferences using namespaced keys', () async {
      final store = _MemoryPreferencesStore();
      final repository = AppPreferencesRepository(store: store);

      await repository.save(
        const AppPreferences(
          themeMode: ThemeMode.system,
          playbackSpeed: 1.5,
          readerPageSpacing: ReaderPageSpacing.relaxed,
        ),
      );

      expect(store.values['app.theme_mode'], 'system');
      expect(store.values['player.playback_speed'], '1.5');
      expect(store.values['reader.page_spacing'], 'relaxed');
    });
  });

  test('controller restores and persists player and reader preferences', () async {
    final store = _MemoryPreferencesStore()
      ..values['player.playback_speed'] = '1.25';
    final controller = AppPreferencesController(
      repository: AppPreferencesRepository(store: store),
    );

    await controller.initialize();
    expect(controller.preferences.value.playbackSpeed, 1.25);

    await controller.setPlaybackSpeed(2);
    await controller.setReaderPageSpacing(ReaderPageSpacing.compact);

    expect(controller.preferences.value.playbackSpeed, 2);
    expect(controller.preferences.value.readerPageSpacing, ReaderPageSpacing.compact);
    expect(store.values['player.playback_speed'], '2.0');
    expect(store.values['reader.page_spacing'], 'compact');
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
