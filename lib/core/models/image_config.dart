enum AppImageType {
  profile,
  kantin,
  menu,
}

class ImageConfig {
  final int width;
  final int height;

  // Sasaran ukuran setelah kompresi.
  final int targetBytes;

  // Batas maksimum bucket Supabase.
  final int maxBytes;

  const ImageConfig({
    required this.width,
    required this.height,
    required this.targetBytes,
    required this.maxBytes,
  });

  double get aspectRatio => width / height;

  static ImageConfig forType(AppImageType type) {
    switch (type) {
      case AppImageType.profile:
        return const ImageConfig(
          width: 512,
          height: 512,
          targetBytes: 100000,
          maxBytes: 500000,
        );

      case AppImageType.kantin:
        return const ImageConfig(
          width: 1280,
          height: 720,
          targetBytes: 300000,
          maxBytes: 1000000,
        );

      case AppImageType.menu:
        return const ImageConfig(
          width: 800,
          height: 800,
          targetBytes: 200000,
          maxBytes: 500000,
        );
    }
  }
}