import 'package:material_ui/material_ui.dart';

/// User-configurable preferences shared across the application.
final class AppPreferences {
  const AppPreferences({this.themeMode = ThemeMode.dark});

  static const defaults = AppPreferences();

  final ThemeMode themeMode;

  static AppPreferences fromStorage({required String? themeMode}) {
    return AppPreferences(
      themeMode: switch (themeMode) {
        'system' => ThemeMode.system,
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => defaults.themeMode,
      },
    );
  }

  String get storedThemeMode => switch (themeMode) {
    ThemeMode.system => 'system',
    ThemeMode.light => 'light',
    ThemeMode.dark => 'dark',
  };

  AppPreferences copyWith({ThemeMode? themeMode}) {
    return AppPreferences(themeMode: themeMode ?? this.themeMode);
  }

  @override
  bool operator ==(Object other) =>
      other is AppPreferences && other.themeMode == themeMode;

  @override
  int get hashCode => themeMode.hashCode;
}
