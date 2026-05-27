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
  static const darkSkeleton = Color(0xff403d52);

  static const lightBase = Color(0xFFfaf4ed);
  static const lightSurface = Color(0xFFfffaf3);
  static const lightOverlay = Color(0xFFf2e9e1);
  static const lightText = Color(0xff575279);
  static const lightPrimary = Color(0xff907aa9);
  static const lightMuted = Color(0xff9893a5);
  static const lightSubtle = Color(0xff797593);
  static const lightBottomBar = Color(0xfff4ede8);
  static const lightSkeleton = Color(0xffdfdad9);
}

// helper
Color adaptiveColor(
  BuildContext context, {
  required Color light,
  required Color dark,
}) {
  return Theme.of(context).brightness == Brightness.dark ? dark : light;
}
