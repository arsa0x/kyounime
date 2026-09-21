import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:kyounime/core/theme/theme.dart";
import "package:kyounime/providers/shared_preferences.dart";
import "package:kyounime/storage/database/database.dart";
import "package:kyounime/providers/user_preference.dart";
import "package:kyounime/providers/database.dart";
import "package:kyounime/router.dart";
import "package:shared_preferences/shared_preferences.dart";

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final db = AppDatabase();
  final prefs = await SharedPreferences.getInstance();

  runApp(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWith((ref) {
          ref.onDispose(() => db.close());
          return db;
        }),
        sharedPrefsProvider.overrideWithValue(prefs),
      ],
      child: Root(),
    ),
  );
}

class Root extends ConsumerWidget {
  const Root({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(preferencesProvider);

    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      themeMode: prefs.themeMode,
      darkTheme: darkTheme,
      theme: lightTheme,
    );
  }
}
