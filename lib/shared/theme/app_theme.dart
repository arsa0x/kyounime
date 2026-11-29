import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

abstract final class AppTheme {
  static ThemeData get dark {
    const colorScheme = ColorScheme(
      brightness: Brightness.dark,
      primary: AppColors.blue,
      onPrimary: AppColors.crust,
      primaryContainer: AppColors.surface1,
      onPrimaryContainer: AppColors.text,
      secondary: AppColors.teal,
      onSecondary: AppColors.crust,
      secondaryContainer: AppColors.surface0,
      onSecondaryContainer: AppColors.text,
      tertiary: AppColors.peach,
      onTertiary: AppColors.crust,
      tertiaryContainer: AppColors.surface1,
      onTertiaryContainer: AppColors.text,
      error: AppColors.red,
      onError: AppColors.crust,
      errorContainer: AppColors.surface1,
      onErrorContainer: AppColors.red,
      surface: AppColors.base,
      onSurface: AppColors.text,
      surfaceDim: AppColors.crust,
      surfaceBright: AppColors.surface2,
      surfaceContainerLowest: AppColors.crust,
      surfaceContainerLow: AppColors.mantle,
      surfaceContainer: AppColors.base,
      surfaceContainerHigh: AppColors.surface0,
      surfaceContainerHighest: AppColors.surface1,
      onSurfaceVariant: AppColors.subtext0,
      outline: AppColors.overlay0,
      outlineVariant: AppColors.surface0,
      shadow: AppColors.crust,
      scrim: AppColors.crust,
      inverseSurface: AppColors.text,
      onInverseSurface: AppColors.base,
      inversePrimary: AppColors.sapphire,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.crust,
      canvasColor: AppColors.base,
      dividerColor: AppColors.surface0,
      cardTheme: const CardThemeData(
        color: AppColors.mantle,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
          side: BorderSide(color: AppColors.surface0),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.crust,
        foregroundColor: AppColors.text,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
      ),
      textTheme: const TextTheme(
        bodyLarge: TextStyle(color: AppColors.text),
        bodyMedium: TextStyle(color: AppColors.text),
        bodySmall: TextStyle(color: AppColors.subtext0),
        titleLarge: TextStyle(
          color: AppColors.text,
          fontWeight: FontWeight.w600,
        ),
        titleMedium: TextStyle(
          color: AppColors.text,
          fontWeight: FontWeight.w600,
        ),
        titleSmall: TextStyle(
          color: AppColors.text,
          fontWeight: FontWeight.w500,
        ),
        headlineMedium: TextStyle(
          color: AppColors.text,
          fontWeight: FontWeight.w700,
        ),
        labelLarge: TextStyle(
          color: AppColors.text,
          fontWeight: FontWeight.w600,
        ),
      ),
      iconTheme: const IconThemeData(color: AppColors.subtext1),
      listTileTheme: const ListTileThemeData(
        iconColor: AppColors.subtext1,
        textColor: AppColors.text,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.mantle,
        hintStyle: const TextStyle(color: AppColors.overlay1),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.surface0),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.surface0),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.blue, width: 1.5),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.mantle,
        indicatorColor: AppColors.surface0,
        surfaceTintColor: Colors.transparent,
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            color: selected ? AppColors.subtext0 : AppColors.overlay0,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData>((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? AppColors.subtext0 : AppColors.overlay0,
          );
        }),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.blue,
        linearTrackColor: AppColors.surface0,
        circularTrackColor: AppColors.surface0,
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: AppColors.surface1,
        contentTextStyle: TextStyle(color: AppColors.text),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
