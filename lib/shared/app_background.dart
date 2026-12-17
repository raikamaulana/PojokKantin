
import 'package:flutter/material.dart';

import '../core/app_gradients.dart';
import '../core/constants/app_assets.dart';
import '../core/theme.dart';

enum AppBackgroundVariant {
  solid,
  gradient,
  abstractImage,
  abstractOverlay,
  foodPattern,
}

class AppBackground extends StatelessWidget {
  final Widget child;

  final AppBackgroundVariant variant;

  final Color? backgroundColor;
  final Gradient? gradient;

  final Color overlayColor;
  final double overlayOpacity;

  const AppBackground({
    super.key,
    required this.child,
    this.variant = AppBackgroundVariant.gradient,
    this.backgroundColor,
    this.gradient,
    this.overlayColor = AppTheme.primary,
    this.overlayOpacity = 0.12,
  });

  double get _opacity =>
      overlayOpacity.clamp(0.0, 1.0).toDouble();

  @override
  Widget build(BuildContext context) {
    final useGradient =
        variant == AppBackgroundVariant.gradient ||
        variant == AppBackgroundVariant.abstractOverlay;

    return Container(
      decoration: BoxDecoration(
        color: backgroundColor ?? AppTheme.warmCream,

        gradient: useGradient
            ? gradient ?? AppGradients.pageBackground
            : null,
      ),

      child: Stack(
        children: [
          if (variant ==
              AppBackgroundVariant.abstractImage)
            Positioned.fill(
              child: IgnorePointer(
                child: Image.asset(
                  AppAssets.abstractBackground,
                  fit: BoxFit.cover,
                ),
              ),
            ),

          if (variant ==
              AppBackgroundVariant.abstractOverlay)
            Positioned.fill(
              child: IgnorePointer(
                child: Image.asset(
                  AppAssets.abstractOverlayPortrait,
                  fit: BoxFit.fill,

                  color: overlayColor.withValues(
                    alpha: _opacity,
                  ),

                  colorBlendMode: BlendMode.srcIn,
                ),
              ),
            ),

          if (variant ==
              AppBackgroundVariant.foodPattern)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    image: DecorationImage(
                      image: const AssetImage(
                        AppAssets.foodPatternLight,
                      ),
                      repeat: ImageRepeat.repeat,
                      scale: 4,
                      colorFilter: ColorFilter.mode(
                        overlayColor.withValues(
                          alpha: _opacity,
                        ),
                        BlendMode.srcIn,
                      ),
                    ),
                  ),
                ),
              ),
            ),

          SizedBox.expand(
            child: child,
          ),
        ],
      ),
    );
  }
}
