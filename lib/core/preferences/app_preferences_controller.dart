import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'app_preferences.dart';
import 'app_preferences_repository.dart';

/// Owns the in-memory preferences and coordinates persistence.
final class AppPreferencesController {
  AppPreferencesController({AppPreferencesRepository? repository})
    : _repository = repository ?? AppPreferencesRepository();

  static final instance = AppPreferencesController();

  final AppPreferencesRepository _repository;

  final ValueNotifier<AppPreferences> preferences = ValueNotifier(
    AppPreferences.defaults,
  );

  Future<void> initialize() async {
    preferences.value = await _repository.load();
  }

  Future<void> setThemeMode(ThemeMode themeMode) async {
    await _update(preferences.value.copyWith(themeMode: themeMode));
  }

  Future<void> setPlaybackSpeed(double speed) async {
    if (!AppPreferences.playbackSpeeds.contains(speed)) {
      throw ArgumentError.value(speed, 'speed', 'Unsupported playback speed.');
    }
    await _update(preferences.value.copyWith(playbackSpeed: speed));
  }

  Future<void> setReaderPageSpacing(ReaderPageSpacing spacing) async {
    await _update(preferences.value.copyWith(readerPageSpacing: spacing));
  }

  Future<void> _update(AppPreferences updated) async {
    await _repository.save(updated);
    preferences.value = updated;
  }
}
