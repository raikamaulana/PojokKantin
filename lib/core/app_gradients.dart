import 'package:flutter/material.dart';

enum AppCardVariant {
  white,
  maroon,
  peach,
  sage,
  blush,
  cream,
  lavender,
}

class AppGradients {
  AppGradients._();

  static const LinearGradient maroon =
      LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF590D18),
      Color(0xFFAA263D),
    ],
  );

  static const LinearGradient peach =
      LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFFFF3E8),
      Color(0xFFF5C9AE),
    ],
  );

  static const LinearGradient sage =
      LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFF1F7ED),
      Color(0xFFCCDCC6),
    ],
  );

  static const LinearGradient blush =
      LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFFFF5F6),
      Color(0xFFEDCAD4),
    ],
  );

  static const LinearGradient cream =
      LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFFFFBF5),
      Color(0xFFF0E1CD),
    ],
  );

  static const LinearGradient lavender =
      LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFF7F2FC),
      Color(0xFFE0D5F1),
    ],
  );

  static const LinearGradient pageBackground =
      LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color(0xFFFFFBF7),
      Color(0xFFFAF0EE),
    ],
  );

  static LinearGradient? forVariant(
    AppCardVariant variant,
  ) {
    switch (variant) {
      case AppCardVariant.white:
        return null;

      case AppCardVariant.maroon:
        return maroon;

      case AppCardVariant.peach:
        return peach;

      case AppCardVariant.sage:
        return sage;

      case AppCardVariant.blush:
        return blush;

      case AppCardVariant.cream:
        return cream;

      case AppCardVariant.lavender:
        return lavender;
    }
  }
}