import 'package:material_ui/material_ui.dart';
import 'package:kyounime/shared/theme/app_theme.dart';

import 'router.dart';

class KyouNimeApp extends StatelessWidget {
  const KyouNimeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'KyouNime',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      theme: AppTheme.dark,
      darkTheme: AppTheme.dark,
      routerConfig: appRouter,
    );
  }
}
