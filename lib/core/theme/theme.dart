import 'package:flutter/material.dart';
import 'package:kyounime/core/theme/colors.dart';

final darkTheme = ThemeData(
  brightness: Brightness.dark,
  fontFamily: 'Inter',
  useMaterial3: true,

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
);

final lightTheme = ThemeData(
  brightness: Brightness.light,
  fontFamily: 'Inter',
  useMaterial3: true,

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
);
