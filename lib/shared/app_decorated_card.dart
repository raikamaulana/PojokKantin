
import 'package:flutter/material.dart';

import '../core/app_gradients.dart';
import '../core/constants/app_assets.dart';
import '../core/constants/app_spacing.dart';
import '../core/theme.dart';

class AppDecoratedCard extends StatelessWidget {
  final Widget child;

  final AppCardVariant variant;

  final EdgeInsetsGeometry padding;
  final double radius;
  final double? height;

  final bool showPattern;
  final bool showAbstract;
  final bool useAbstractImage;
  final bool showBorder;
  final bool showShadow;

  final Color? overlayColor;
  final double overlayOpacity;

  final VoidCallback? onTap;

  const AppDecoratedCard({
    super.key,
    required this.child,
    this.variant = AppCardVariant.white,
    this.padding = const EdgeInsets.all(
      AppSpacing.pagePadding,
    ),
    this.radius = AppSpacing.cardRadius,
    this.height,
    this.showPattern = false,
    this.showAbstract = false,
    this.useAbstractImage = false,
    this.showBorder = false,
    this.showShadow = false,
    this.overlayColor,
    this.overlayOpacity = 0.20,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = variant == AppCardVariant.maroon;

    final tint = overlayColor ??
        (isDark ? Colors.white : AppTheme.primary);

    final opacity =
        overlayOpacity.clamp(0.0, 1.0).toDouble();

    final borderRadius =
        BorderRadius.circular(radius);

    return Container(
      width: double.infinity,
      height: height,

      decoration: BoxDecoration(
        color: AppTheme.surface,

        gradient: AppGradients.forVariant(
          variant,
        ),

        borderRadius: borderRadius,

        border: showBorder
            ? Border.all(
                color: AppTheme.divider,
              )
            : null,

        boxShadow: showShadow
            ? [
                BoxShadow(
                  color: Colors.black.withValues(
                    alpha: 0.05,
                  ),
                  blurRadius: 18,
                  offset: const Offset(0, 5),
                ),
              ]
            : null,
      ),

      child: ClipRRect(
        borderRadius: borderRadius,

        child: Stack(
          children: [
            // Abstract background berwarna.
            if (useAbstractImage)
              Positioned.fill(
                child: IgnorePointer(
                  child: Image.asset(
                    AppAssets.abstractCard,
                    fit: BoxFit.cover,
                  ),
                ),
              ),

            // Transparent abstract overlay.
            if (showAbstract)
              Positioned.fill(
                child: IgnorePointer(
                  child: Image.asset(
                    AppAssets.abstractOverlayLandscape,
                    fit: BoxFit.fill,

                    color: tint.withValues(
                      alpha: opacity,
                    ),

                    colorBlendMode: BlendMode.srcIn,
                  ),
                ),
              ),

            // Food doodle pattern.
            if (showPattern)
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
                          tint.withValues(
                            alpha: opacity,
                          ),
                          BlendMode.srcIn,
                        ),
                      ),
                    ),
                  ),
                ),
              ),

            // Konten dan efek sentuhan.
            Material(
              color: Colors.transparent,

              child: InkWell(
                onTap: onTap,
                borderRadius: borderRadius,

                child: Container(
                  width: double.infinity,
                  padding: padding,
                  child: child,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
