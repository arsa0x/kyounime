import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kyounime/core/styles/colors.dart';

class AppTheme {
  static ThemeData get lightTheme {
    final base = ThemeData.light(useMaterial3: true);
    return base.copyWith(
      brightness: Brightness.light,

      iconTheme: IconThemeData(color: AppColors.lightText),
      scaffoldBackgroundColor: AppColors.lightBase,
      canvasColor: AppColors.lightBase,
      appBarTheme: AppBarTheme(backgroundColor: AppColors.lightBase),

      textTheme: GoogleFonts.interTextTheme(base.textTheme).apply(
        bodyColor: AppColors.lightText,
        displayColor: AppColors.lightText,
      ),

      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: AppColors.lightBottomBar,
        selectedItemColor: AppColors.lightPrimary,
        unselectedItemColor: AppColors.lightMuted,
        type: BottomNavigationBarType.fixed,
        selectedLabelStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        elevation: 0,
      ),
    );
  }

  static ThemeData get darkTheme {
    final base = ThemeData.dark(useMaterial3: true);

    return base.copyWith(
      brightness: Brightness.dark,

      iconTheme: IconThemeData(color: AppColors.darkText),

      scaffoldBackgroundColor: AppColors.darkBase,
      canvasColor: AppColors.darkBase,
      appBarTheme: AppBarTheme(backgroundColor: AppColors.darkBase),

      textTheme: GoogleFonts.interTextTheme(
        base.textTheme,
      ).apply(bodyColor: AppColors.darkText, displayColor: AppColors.darkText),

      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: AppColors.darkBottomBar,
        selectedItemColor: AppColors.darkPrimary,
        unselectedItemColor: AppColors.darkMuted,
        type: BottomNavigationBarType.fixed,
        selectedLabelStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        elevation: 0,
      ),
    );
  }
}
