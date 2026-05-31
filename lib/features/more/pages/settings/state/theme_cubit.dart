import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kyounime/core/repository/settings_repository.dart';

class ThemeCubit extends Cubit<ThemeMode> {
  ThemeCubit(this.repository, ThemeMode initialTheme) : super(initialTheme);

  final SettingsRepository repository;

  Future<void> loadTheme() async {
    final theme = await repository.getTheme();
    emit(theme);
  }

  Future<void> toggleTheme(bool isDark) async {
    final mode = isDark ? ThemeMode.dark : ThemeMode.light;
    await repository.saveTheme(mode);
    emit(mode);
  }

  Future<void> setSystemTheme() async {
    await repository.saveTheme(ThemeMode.system);

    emit(ThemeMode.system);
  }
}
