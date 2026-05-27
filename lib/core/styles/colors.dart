import 'package:flutter/material.dart';

class AppColors {
  static const darkBase = Color(0xFF191724);
  static const darkSurface = Color(0xFF1f1d2e);
  static const darkOverlay = Color(0xFF26233a);
  static const darkText = Color(0xffe0def4);
  static const darkPrimary = Color(0xffc4a7e7);
  static const darkMuted = Color(0xff6e6a86);
  static const darkSubtle = Color(0xff908caa);
  static const darkBottomBar = Color(0xff21202e);

  static const lightBase = Color(0xFFfaf4ed);
  static const lightSurface = Color(0xFFfffaf3);
  static const lightOverlay = Color(0xFFf2e9e1);
  static const lightText = Color(0xff575279);
  static const lightPrimary = Color(0xff907aa9);
  static const lightMuted = Color(0xff9893a5);
  static const lightSubtle = Color(0xff797593);
  static const lightBottomBar = Color(0xfff4ede8);
}

// Color.fromRGBO(33, 32, 46, 0.8);
// static const darkCard = Color(0xFF18181B);
// static const darkPrimary = Color(0xFFA78BFA);
// static const darkPrimaryFg = Color(0xFF09090B);
// static const darkSecondary = Color(0xFF27272A);
// static const darkSecondaryFg = Color(0xFFF4F4F5);
// static const darkMuted = Color(0xFF27272A);
// static const darkMutedFg = Color(0xFFA1A1AA);
// static const darkAccent = Color(0xFF8B5CF6);
// static const darkDestructive = Color(0xFFEF4444);
// static const darkBorder = Color(0xFF27272A);

// static const lightBg = Color(0xFFFFFFFF);
// static const lightFg = Color(0xFF18181B);
// static const lightCard = Color(0xFFFFFFFF);
// static const lightPrimary = Color(0xFF7C3AED);
// static const lightPrimaryFg = Color(0xFFFFFFFF);
// static const lightSecondary = Color(0xFFF4F4F5);
// static const lightSecondaryFg = Color(0xFF27272A);
// static const lightMuted = Color(0xFFF4F4F5);
// static const lightMutedFg = Color(0xFF71717A);
// static const lightAccent = Color(0xFFEDE9FE);
// static const lightDestructive = Color(0xFFDC2626);
// static const lightBorder = Color(0xFFE4E4E7);

// class AppColors {
//   static const lightBg = Color(0xFFFFFFFF);
//   static const lightFg = Color(0xFF252525);
//   static const lightCard = Color(0xFFFFFFFF);
//   static const lightPrimary = Color(0xFF030213);
//   static const lightPrimaryFg = Color(0xFFFFFFFF);
//   static const lightSecondary = Color(0xFFF1F3F9);
//   static const lightSecondaryFg = Color(0xFF030213);
//   static const lightMuted = Color(0xFFECECF0);
//   static const lightMutedFg = Color(0xFF717182);
//   static const lightAccent = Color(0xFFE9EBEF);
//   static const lightDestructive = Color(0xFFD4183D);
//   static const lightBorder = Color(0x1A000000);

//   static const darkBg = Color(0xFF0A0A0F);
//   static const darkFg = Color(0xFFF0F0F5);
//   static const darkCard = Color(0xFF14141F);
//   static const darkPrimary = Color(0xFFA855F7);
//   static const darkPrimaryFg = Color(0xFFF0F0F5);
//   static const darkSecondary = Color(0xFF1E1E2E);
//   static const darkMutedFg = Color(0xFF888899);
//   static const darkAccent = Color(0xFF3B82F6);
//   static const darkDestructive = Color(0xFFEF4444);
//   static const darkBorder = Color(0x26A855F7);
// }

// helper
Color adaptiveColor(
  BuildContext context, {
  required Color light,
  required Color dark,
}) {
  return Theme.of(context).brightness == Brightness.dark ? dark : light;
}
