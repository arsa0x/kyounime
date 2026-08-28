import 'package:flutter/material.dart';
import 'package:kyounime/core/theme/colors.dart';

final darkTheme = ThemeData(
  brightness: Brightness.dark,
  fontFamily: "Inter",
  colorScheme: ColorScheme.fromSeed(
    brightness: Brightness.dark,
    seedColor: DarkColors.primaryDark,
    surface: DarkColors.darkBackground,
    primary: DarkColors.primaryDark,
  ),
);

final lightTheme = ThemeData(
  brightness: Brightness.light,
  fontFamily: "Inter",
  colorScheme: ColorScheme.fromSeed(
    brightness: Brightness.light,
    seedColor: LightColors.primaryLight,
    surface: LightColors.lightBackground,
    primary: LightColors.primaryLight,
  ),
);
