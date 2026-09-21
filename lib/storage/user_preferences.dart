import 'package:flutter/material.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';

class UserPreferences {
  final ThemeMode themeMode;
  final String languageCode;

  const UserPreferences({required this.languageCode, required this.themeMode});

  UserPreferences copyWith({ThemeMode? themeMode, String? languageCode}) {
    return UserPreferences(
      themeMode: themeMode ?? this.themeMode,
      languageCode: languageCode ?? this.languageCode,
    );
  }
}

class PreferencesNotifier extends StateNotifier<UserPreferences> {
  final SharedPreferences _prefs;

  PreferencesNotifier(this._prefs)
    : super(
        UserPreferences(
          themeMode: ThemeMode.values.byName(
            _prefs.getString('theme_mode') ?? 'system',
          ),
          languageCode: _prefs.getString('language_code') ?? 'id',
        ),
      );

  void setThemeMode(ThemeMode mode) {
    _prefs.setString('theme_mode', mode.name);
    state = state.copyWith(themeMode: mode);
  }

  void setLanguageCode(String code) {
    _prefs.setString('language_code', code);
    state = state.copyWith(languageCode: code);
  }
}
