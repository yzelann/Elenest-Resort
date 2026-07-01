import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../utils/constants.dart';

/// Brand theme — Playfair Display headings, Poppins body (matches Figma spec).
class AppTheme {
  static ThemeData light() {
    final poppins = GoogleFonts.poppinsTextTheme();
    final playfair = GoogleFonts.playfairDisplayTextTheme();

    final textTheme = poppins.copyWith(
      displayLarge: playfair.displayLarge?.copyWith(color: AppColors.dark),
      displayMedium: playfair.displayMedium?.copyWith(color: AppColors.dark),
      displaySmall: playfair.displaySmall?.copyWith(color: AppColors.dark),
      headlineLarge: playfair.headlineLarge?.copyWith(
        color: AppColors.dark,
        fontWeight: FontWeight.w700,
      ),
      headlineMedium: playfair.headlineMedium?.copyWith(
        color: AppColors.dark,
        fontWeight: FontWeight.w700,
      ),
      headlineSmall: playfair.headlineSmall?.copyWith(
        color: AppColors.dark,
        fontWeight: FontWeight.w700,
      ),
      titleLarge: poppins.titleLarge?.copyWith(fontWeight: FontWeight.w600),
      titleMedium: poppins.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      bodyLarge: poppins.bodyLarge?.copyWith(height: 1.5),
      bodyMedium: poppins.bodyMedium?.copyWith(height: 1.5),
      labelLarge: poppins.labelLarge?.copyWith(
        fontWeight: FontWeight.w600,
        letterSpacing: 0.4,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      textTheme: textTheme,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.pink,
        primary: AppColors.pink,
        secondary: AppColors.green,
        surface: AppColors.surface,
      ),
      scaffoldBackgroundColor: AppColors.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.pink,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: GoogleFonts.poppins(
          color: Colors.white,
          fontSize: 17,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 2,
        color: AppColors.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.pink,
          foregroundColor: Colors.white,
          textStyle: GoogleFonts.poppins(
            fontWeight: FontWeight.w600,
            letterSpacing: 0.3,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        indicatorColor: AppColors.pink.withValues(alpha: 0.15),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return GoogleFonts.poppins(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? AppColors.pink : Colors.grey.shade600,
          );
        }),
      ),
      drawerTheme: const DrawerThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.horizontal(right: Radius.circular(24)),
        ),
      ),
    );
  }
}
