import 'package:flutter/material.dart';

import '../core/constants/app_assets.dart';

/// Uses the exported artwork as-is: no recoloring, no cropping, no stretching.
class PojokKantinLogo extends StatelessWidget {
  const PojokKantinLogo({
    super.key,
    required this.size,
    this.onDarkBackground = true,
  });

  final double size;
  final bool onDarkBackground;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: Image.asset(
        onDarkBackground
            ? AppAssets.pojokKantinLogoLight
            : AppAssets.pojokKantinLogoDark,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        semanticLabel: 'Pojok Kantin',
        errorBuilder: (context, error, stackTrace) {
          // Keep navigation usable if the local artwork has not been installed.
          return Center(
            child: Icon(
              Icons.storefront_rounded,
              color: onDarkBackground ? Colors.white : const Color(0xFF800000),
              size: size * 0.52,
              semanticLabel: 'Pojok Kantin',
            ),
          );
        },
      ),
    );
  }
}
