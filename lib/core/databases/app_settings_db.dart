import 'package:isar_community/isar.dart';

part "app_settings_db.g.dart";

@collection
class AppSettingsDb {
  Id id = 0;
  String theme = "system";
}
