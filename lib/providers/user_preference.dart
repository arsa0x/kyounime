import 'package:flutter_riverpod/legacy.dart';
import 'package:kyounime/providers/shared_preferences.dart';
import 'package:kyounime/storage/user_preferences.dart';

final preferencesProvider =
    StateNotifierProvider<PreferencesNotifier, UserPreferences>((ref) {
      final prefs = ref.watch(sharedPrefsProvider);
      return PreferencesNotifier(prefs);
    });
