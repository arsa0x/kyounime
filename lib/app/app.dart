import 'package:material_ui/material_ui.dart';
import 'package:kyounime/core/preferences/app_preferences_controller.dart';
import 'package:kyounime/shared/theme/app_theme.dart';

import 'router.dart';

class KyouNimeApp extends StatelessWidget {
  const KyouNimeApp({super.key});

  @override
  Widget build(BuildContext context) {
    final preferences = AppPreferencesController.instance.preferences;

    return AnimatedBuilder(
      animation: preferences,
      builder: (context, _) => MaterialApp.router(
        title: 'KyouNime',
        debugShowCheckedModeBanner: false,
        themeMode: preferences.value.themeMode,
        theme: AppTheme.dark,
        darkTheme: AppTheme.dark,
        routerConfig: appRouter,
      ),
    );
  }
}
