import 'dart:io';

import 'package:get_it/get_it.dart';
import 'package:kyounime/plugins/plugin_executor.dart';
import 'package:kyounime/plugins/plugin_manager.dart';
import 'package:kyounime/plugins/plugin_repository.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

final locator = GetIt.instance;

void setupLocator() {
  locator.registerLazySingletonAsync<Directory>(
    () async => await getApplicationSupportDirectory(),
  );

  // ============================================================
  //                      PLUGIN REGISTER
  // ============================================================

  locator.registerLazySingleton<PluginRepository>(
    () => PluginRepository(
      assetLoader: rootBundle.loadString,
      rootProvider: () async {
        final supportDir = await locator.getAsync<Directory>();
        return Directory(p.join(supportDir.path, 'plugins'));
      },
    ),
  );
  locator.registerLazySingleton<PluginExecutor>(() => IsolateExecutor());

  locator.registerLazySingleton<PluginManager>(
    () => PluginManager(
      executor: locator<PluginExecutor>(),
      repository: locator<PluginRepository>(),
    ),
  );
}
