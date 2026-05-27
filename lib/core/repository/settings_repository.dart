import 'package:flutter/material.dart';
import 'package:isar_community/isar.dart';
import 'package:kyounime/core/databases/app_settings_db.dart';

class SettingsRepository {
  final Isar isar;

  SettingsRepository(this.isar);

  Future<ThemeMode> getTheme() async {
    final data = await isar.appSettingsDbs.get(0);
    switch (data?.theme) {
      case 'dark':
        return ThemeMode.dark;
      case 'light':
        return ThemeMode.light;
      default:
        return ThemeMode.system;
    }
  }

  Future<void> saveTheme(ThemeMode mode) async {
    final data = await isar.appSettingsDbs.get(0) ?? AppSettingsDb();

    data.theme = switch (mode) {
      ThemeMode.dark => 'dark',
      ThemeMode.light => 'light',
      ThemeMode.system => 'system',
    };

    await isar.writeTxn(() async {
      await isar.appSettingsDbs.put(data);
    });
  }
}
