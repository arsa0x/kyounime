import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kyounime/providers/user_preference.dart';

class UserPage extends ConsumerWidget {
  const UserPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(preferencesProvider);
    final currentThemeMode = prefs.themeMode;

    void updateTheme(ThemeMode? val) {
      if (val != null) {
        ref.read(preferencesProvider.notifier).setThemeMode(val);
      }
    }

    return SafeArea(
      child: ListView(
        children: [
          Text("current theme: $currentThemeMode"),
          RadioGroup<ThemeMode>(
            onChanged: updateTheme,
            groupValue: currentThemeMode,
            child: Column(
              children: const [
                RadioListTile<ThemeMode>(
                  title: Text("System"),
                  value: ThemeMode.system,
                ),
                RadioListTile<ThemeMode>(
                  title: Text("Dark"),
                  value: ThemeMode.dark,
                ),
                RadioListTile<ThemeMode>(
                  title: Text("Light"),
                  value: ThemeMode.light,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
