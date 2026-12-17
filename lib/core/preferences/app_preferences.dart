import 'package:material_ui/material_ui.dart';

enum ReaderPageSpacing {
  compact('Compact', 4),
  normal('Normal', 12),
  relaxed('Relaxed', 24);

  const ReaderPageSpacing(this.label, this.gap);

  final String label;
  final double gap;

  static ReaderPageSpacing fromStorage(String? value) => switch (value) {
    'compact' => ReaderPageSpacing.compact,
    'relaxed' => ReaderPageSpacing.relaxed,
    'normal' => ReaderPageSpacing.normal,
    _ => AppPreferences.defaults.readerPageSpacing,
  };

  String get storageValue => name;
}

/// User-configurable preferences shared across the application.
final class AppPreferences {
  const AppPreferences({
    this.themeMode = ThemeMode.dark,
    this.playbackSpeed = 1,
    this.readerPageSpacing = ReaderPageSpacing.normal,
  });

  static const defaults = AppPreferences();
  static const playbackSpeeds = <double>[0.75, 1, 1.25, 1.5, 2];

  final ThemeMode themeMode;
  final double playbackSpeed;
  final ReaderPageSpacing readerPageSpacing;

  static AppPreferences fromStorage({
    required String? themeMode,
    String? playbackSpeed,
    String? readerPageSpacing,
  }) {
    final parsedSpeed = double.tryParse(playbackSpeed ?? '');
    return AppPreferences(
      themeMode: switch (themeMode) {
        'system' => ThemeMode.system,
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => defaults.themeMode,
      },
      playbackSpeed: parsedSpeed != null && playbackSpeeds.contains(parsedSpeed)
          ? parsedSpeed
          : defaults.playbackSpeed,
      readerPageSpacing: ReaderPageSpacing.fromStorage(readerPageSpacing),
    );
  }

  String get storedThemeMode => switch (themeMode) {
    ThemeMode.system => 'system',
    ThemeMode.light => 'light',
    ThemeMode.dark => 'dark',
  };

  String get storedPlaybackSpeed => playbackSpeed.toString();

  AppPreferences copyWith({
    ThemeMode? themeMode,
    double? playbackSpeed,
    ReaderPageSpacing? readerPageSpacing,
  }) {
    return AppPreferences(
      themeMode: themeMode ?? this.themeMode,
      playbackSpeed: playbackSpeed ?? this.playbackSpeed,
      readerPageSpacing: readerPageSpacing ?? this.readerPageSpacing,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AppPreferences &&
      other.themeMode == themeMode &&
      other.playbackSpeed == playbackSpeed &&
      other.readerPageSpacing == readerPageSpacing;

  @override
  int get hashCode => Object.hash(themeMode, playbackSpeed, readerPageSpacing);
}
