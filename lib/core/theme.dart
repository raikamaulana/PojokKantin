import 'package:flutter/material.dart';
import 'app_typography.dart';

class AppTheme {
  AppTheme._();

  // Warna utama Pojok Kantin
  static const Color primary = Color(0xFF800000);
  static const Color accent = Color(0xFFD6333F);
  static const Color tint = Color(0xFFF6E3E5);
  static const Color background = Color(0xFFFAF7F7);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color textPrimary = Color(0xFF1F1A1A);
  static const Color textSecondary = Color(0xFF6B5F5F);
  static const Color divider = Color(0xFFE6DEDE);

  // Extended Modern Campus Food palette.
  static const Color deepMaroon = Color(0xFF590D18);
  static const Color warmCream = Color(0xFFFFF8F0);
  static const Color softBlush = Color(0xFFFBE9EB);
  static const Color peach = Color(0xFFFCE4D6);
  static const Color sage = Color(0xFFE8F0E5);
  static const Color warmSand = Color(0xFFF4EBDD);
  static const Color lavender = Color(0xFFF0EAF8);

  // Functional colors.
  static const Color success = Color(0xFF298754);
  static const Color warning = Color(0xFFD99A27);
  static const Color error = Color(0xFFC93640);
  static const Color info = Color(0xFF427BB8);

  static ThemeData get lightTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: Brightness.light,
    ).copyWith(
      primary: primary,
      onPrimary: Colors.white,
      secondary: accent,
      onSecondary: Colors.white,
      primaryContainer: tint,
      surface: surface,
      onSurface: textPrimary,
      outline: divider,
    );

    final theme = ThemeData(
      useMaterial3: true,
      fontFamily: AppTypography.bodyFont,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: background,

      appBarTheme: const AppBarTheme(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        centerTitle: true,
        elevation: 0,
        toolbarHeight: 68,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.only(
            bottomLeft: Radius.circular(22),
            bottomRight: Radius.circular(22),
          ),
        ),
        titleTextStyle: TextStyle(
          fontFamily: AppTypography.headingFont,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),

      cardTheme: CardThemeData(
        color: surface,
        elevation: 1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primary,
          minimumSize: const Size.fromHeight(48),
          side: const BorderSide(color: primary),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: divider),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: divider),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(
            color: primary,
            width: 2,
          ),
        ),
      ),

      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        selectedItemColor: primary,
        unselectedItemColor: textSecondary,
        type: BottomNavigationBarType.fixed,
      ),

      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: accent,
        foregroundColor: Colors.white,
      ),

          dividerColor: divider,
        );

        return theme.copyWith(
          textTheme: AppTypography.apply(theme.textTheme),
        );
      }
}
