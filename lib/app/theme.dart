import 'package:flutter/material.dart';

import './colors.dart';

final darkTheme = ThemeData(
  useMaterial3: true,
  brightness: Brightness.dark,
  fontFamily: 'Inter',

  colorScheme: const ColorScheme(
    brightness: Brightness.dark,

    primary: DarkColors.primary,
    onPrimary: DarkColors.onPrimary,
    primaryContainer: DarkColors.primaryContainer,
    onPrimaryContainer: DarkColors.onPrimaryContainer,

    secondary: DarkColors.secondary,
    onSecondary: DarkColors.onSecondary,
    secondaryContainer: DarkColors.secondaryContainer,
    onSecondaryContainer: DarkColors.onSecondaryContainer,

    tertiary: DarkColors.tertiary,
    onTertiary: DarkColors.onTertiary,
    tertiaryContainer: DarkColors.tertiaryContainer,
    onTertiaryContainer: DarkColors.onTertiaryContainer,

    error: DarkColors.error,
    onError: DarkColors.onError,
    errorContainer: DarkColors.errorContainer,
    onErrorContainer: DarkColors.onErrorContainer,

    surface: DarkColors.surface,
    onSurface: DarkColors.onSurface,
    surfaceDim: DarkColors.surfaceDim,
    surfaceBright: DarkColors.surfaceBright,

    surfaceContainerLowest: DarkColors.surfaceContainerLowest,
    surfaceContainerLow: DarkColors.surfaceContainerLow,
    surfaceContainer: DarkColors.surfaceContainer,
    surfaceContainerHigh: DarkColors.surfaceContainerHigh,
    surfaceContainerHighest: DarkColors.surfaceContainerHighest,

    onSurfaceVariant: DarkColors.onSurfaceVariant,

    outline: DarkColors.outline,
    outlineVariant: DarkColors.outlineVariant,

    scrim: DarkColors.scrim,
  ),

  scaffoldBackgroundColor: DarkColors.background,

  appBarTheme: const AppBarTheme(
    backgroundColor: DarkColors.background,
    foregroundColor: DarkColors.onSurface,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    scrolledUnderElevation: 0,
    centerTitle: false,
  ),

  cardTheme: CardThemeData(
    color: DarkColors.surfaceContainerLow,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    margin: EdgeInsets.zero,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: DarkColors.outlineVariant, width: 0.7),
    ),
  ),

  dividerTheme: const DividerThemeData(
    color: DarkColors.outlineVariant,
    thickness: 0.7,
    space: 1,
  ),

  iconTheme: const IconThemeData(color: DarkColors.onSurfaceVariant, size: 24),

  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      backgroundColor: DarkColors.primary,
      foregroundColor: DarkColors.onPrimary,
      elevation: 0,
      minimumSize: const Size(0, 48),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  ),

  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      foregroundColor: DarkColors.onSurface,
      minimumSize: const Size(0, 44),
      side: const BorderSide(color: DarkColors.outline),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  ),

  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: DarkColors.surfaceContainer,
    hintStyle: const TextStyle(color: DarkColors.onSurfaceVariant),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: DarkColors.outlineVariant),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: DarkColors.outlineVariant),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: DarkColors.primary, width: 1.5),
    ),
  ),

  navigationBarTheme: NavigationBarThemeData(
    backgroundColor: DarkColors.surfaceContainerLow,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    height: 72,
    indicatorColor: DarkColors.primaryContainer,
    labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
    iconTheme: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.selected)) {
        return const IconThemeData(color: DarkColors.primary, size: 23);
      }

      return const IconThemeData(color: DarkColors.onSurfaceVariant, size: 23);
    }),
    labelTextStyle: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.selected)) {
        return const TextStyle(
          color: DarkColors.primary,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        );
      }

      return const TextStyle(
        color: DarkColors.onSurfaceVariant,
        fontSize: 11,
        fontWeight: FontWeight.w500,
      );
    }),
  ),
);

final lightTheme = ThemeData(
  useMaterial3: true,
  brightness: Brightness.light,
  fontFamily: 'Inter',

  colorScheme: const ColorScheme(
    brightness: Brightness.light,

    primary: LightColors.primary,
    onPrimary: LightColors.onPrimary,
    primaryContainer: LightColors.primaryContainer,
    onPrimaryContainer: LightColors.onPrimaryContainer,

    secondary: LightColors.secondary,
    onSecondary: LightColors.onSecondary,
    secondaryContainer: LightColors.secondaryContainer,
    onSecondaryContainer: LightColors.onSecondaryContainer,

    tertiary: LightColors.tertiary,
    onTertiary: LightColors.onTertiary,
    tertiaryContainer: LightColors.tertiaryContainer,
    onTertiaryContainer: LightColors.onTertiaryContainer,

    error: LightColors.error,
    onError: LightColors.onError,
    errorContainer: LightColors.errorContainer,
    onErrorContainer: LightColors.onErrorContainer,

    surface: LightColors.surface,
    onSurface: LightColors.onSurface,
    surfaceDim: LightColors.surfaceDim,
    surfaceBright: LightColors.surfaceBright,

    surfaceContainerLowest: LightColors.surfaceContainerLowest,
    surfaceContainerLow: LightColors.surfaceContainerLow,
    surfaceContainer: LightColors.surfaceContainer,
    surfaceContainerHigh: LightColors.surfaceContainerHigh,
    surfaceContainerHighest: LightColors.surfaceContainerHighest,

    onSurfaceVariant: LightColors.onSurfaceVariant,

    outline: LightColors.outline,
    outlineVariant: LightColors.outlineVariant,

    scrim: LightColors.scrim,
  ),

  scaffoldBackgroundColor: LightColors.background,

  appBarTheme: const AppBarTheme(
    backgroundColor: LightColors.background,
    foregroundColor: LightColors.onSurface,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    scrolledUnderElevation: 0,
    centerTitle: false,
  ),

  cardTheme: CardThemeData(
    color: LightColors.surfaceContainerLowest,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    margin: EdgeInsets.zero,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: LightColors.outlineVariant, width: 0.7),
    ),
  ),

  dividerTheme: const DividerThemeData(
    color: LightColors.outlineVariant,
    thickness: 0.7,
    space: 1,
  ),

  iconTheme: const IconThemeData(color: LightColors.onSurfaceVariant, size: 24),

  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      backgroundColor: LightColors.primary,
      foregroundColor: LightColors.onPrimary,
      elevation: 0,
      minimumSize: const Size(0, 48),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  ),

  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      foregroundColor: LightColors.onSurface,
      minimumSize: const Size(0, 44),
      side: const BorderSide(color: LightColors.outline),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  ),

  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: LightColors.surfaceContainer,
    hintStyle: const TextStyle(color: LightColors.onSurfaceVariant),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: LightColors.outlineVariant),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: LightColors.outlineVariant),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: LightColors.primary, width: 1.5),
    ),
  ),

  navigationBarTheme: NavigationBarThemeData(
    backgroundColor: LightColors.surfaceContainerLowest,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    height: 72,
    indicatorColor: LightColors.primaryContainer,
    labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
    iconTheme: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.selected)) {
        return const IconThemeData(color: LightColors.primary, size: 23);
      }

      return const IconThemeData(color: LightColors.onSurfaceVariant, size: 23);
    }),
    labelTextStyle: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.selected)) {
        return const TextStyle(
          color: LightColors.primary,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        );
      }

      return const TextStyle(
        color: LightColors.onSurfaceVariant,
        fontSize: 11,
        fontWeight: FontWeight.w500,
      );
    }),
  ),
);
