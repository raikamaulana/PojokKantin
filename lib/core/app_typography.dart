
import 'package:flutter/material.dart';

class AppTypography {
  AppTypography._();

  static const String headingFont =
      'PlusJakartaSans';

  static const String bodyFont = 'Poppins';

  static const String handwrittenFont = 'Kalam';

  // Hero headline.
  static const TextStyle hero = TextStyle(
    fontFamily: headingFont,
    fontSize: 28,
    fontWeight: FontWeight.w800,
    height: 1.3,
    letterSpacing: -0.5,
  );

  // Judul halaman.
  static const TextStyle pageTitle = TextStyle(
    fontFamily: headingFont,
    fontSize: 20,
    fontWeight: FontWeight.w700,
    height: 1.4,
  );

  // Judul section.
  static const TextStyle sectionTitle = TextStyle(
    fontFamily: headingFont,
    fontSize: 18,
    fontWeight: FontWeight.w700,
    height: 1.4,
  );

  // Judul card.
  static const TextStyle cardTitle = TextStyle(
    fontFamily: headingFont,
    fontSize: 15,
    fontWeight: FontWeight.w700,
    height: 1.4,
  );

  // Harga makanan.
  static const TextStyle price = TextStyle(
    fontFamily: headingFont,
    fontSize: 18,
    fontWeight: FontWeight.w800,
  );

  // Angka statistik.
  static const TextStyle statistic = TextStyle(
    fontFamily: headingFont,
    fontSize: 30,
    fontWeight: FontWeight.w800,
  );

  // Deskripsi umum.
  static const TextStyle body = TextStyle(
    fontFamily: bodyFont,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.6,
  );

  // Deskripsi kecil.
  static const TextStyle description = TextStyle(
    fontFamily: bodyFont,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 1.6,
  );

  // Caption.
  static const TextStyle caption = TextStyle(
    fontFamily: bodyFont,
    fontSize: 11,
    fontWeight: FontWeight.w500,
    height: 1.5,
  );

  // Tombol.
  static const TextStyle button = TextStyle(
    fontFamily: bodyFont,
    fontSize: 13,
    fontWeight: FontWeight.w600,
  );

  // Tagline dan tulisan dekoratif.
  static const TextStyle handwritten = TextStyle(
    fontFamily: handwrittenFont,
    fontSize: 20,
    fontWeight: FontWeight.w400,
    height: 1.4,
  );

  // Menerapkan typography pada tema Material.
  static TextTheme apply(TextTheme base) {
    return base.copyWith(
      displayLarge: base.displayLarge?.merge(hero),
      displayMedium: base.displayMedium?.merge(hero),
      displaySmall: base.displaySmall?.merge(hero),

      headlineLarge: base.headlineLarge?.merge(hero),
      headlineMedium:
          base.headlineMedium?.merge(pageTitle),
      headlineSmall:
          base.headlineSmall?.merge(pageTitle),

      titleLarge: base.titleLarge?.merge(pageTitle),
      titleMedium:
          base.titleMedium?.merge(sectionTitle),
      titleSmall: base.titleSmall?.merge(cardTitle),

      bodyLarge: base.bodyLarge?.merge(body),
      bodyMedium: base.bodyMedium?.merge(body),
      bodySmall: base.bodySmall?.merge(description),

      labelLarge: base.labelLarge?.merge(button),
      labelMedium: base.labelMedium?.merge(caption),
      labelSmall: base.labelSmall?.merge(caption),
    );
  }
}