import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';

class UserPrefProvider {
  final ThemeMode themeMode;
  final String languageCode;

  const UserPrefProvider({required this.languageCode, required this.themeMode});

  UserPrefProvider copyWith({ThemeMode? themeMode, String? languageCode}) {
    return UserPrefProvider(
      themeMode: themeMode ?? this.themeMode,
      languageCode: languageCode ?? this.languageCode,
    );
  }
}

final sharedPrefsProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError();
});

class PreferencesNotifier extends StateNotifier<UserPrefProvider> {
  final SharedPreferences _prefs;

  PreferencesNotifier(this._prefs)
    : super(
        UserPrefProvider(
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

final preferencesProvider =
    StateNotifierProvider<PreferencesNotifier, UserPrefProvider>((ref) {
      final prefs = ref.watch(sharedPrefsProvider);
      return PreferencesNotifier(prefs);
    });
