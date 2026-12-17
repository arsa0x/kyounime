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
    final updated = preferences.value.copyWith(themeMode: themeMode);
    await _repository.save(updated);
    preferences.value = updated;
  }
}
