import 'package:material_ui/material_ui.dart';

import 'router.dart';

class KyouNimeApp extends StatelessWidget {
  const KyouNimeApp({super.key});

  @override
  Widget build(BuildContext context) {
    const darkColorScheme = ColorScheme.dark(
      primary: Color(0xFFE0E0E0),
      onPrimary: Color(0xFF202020),
      secondary: Color(0xFFBDBDBD),
      surface: Color(0xFF171717),
    );

    return MaterialApp.router(
      title: 'KyouNime',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: const ColorScheme.light(
          primary: Color(0xFF303030),
          secondary: Color(0xFF616161),
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: darkColorScheme,
        scaffoldBackgroundColor: const Color(0xFF111111),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF111111),
          foregroundColor: Color(0xFFF2F2F2),
          elevation: 0,
          centerTitle: false,
        ),
      ),
      routerConfig: appRouter,
    );
  }
}
