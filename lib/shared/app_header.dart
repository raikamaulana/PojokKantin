import 'package:flutter/material.dart';

import '../core/constants/app_assets.dart';
import '../core/constants/app_spacing.dart';
import '../core/theme.dart';

class AppHeader extends AppBar {
  AppHeader({
    super.key,
    required Widget super.title,
    super.leading,
    super.actions,
    super.automaticallyImplyLeading,
    bool showPattern = true,
    double patternOpacity = 0.10,
  }) : super(
          backgroundColor: AppTheme.primary,
          foregroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          centerTitle: true,
          elevation: 0,
          toolbarHeight: AppSpacing.appBarHeight,

          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.only(
              bottomLeft: Radius.circular(AppSpacing.appBarRadius),
              bottomRight: Radius.circular(AppSpacing.appBarRadius),
            ),
          ),

          clipBehavior: Clip.antiAlias,

          flexibleSpace: showPattern
              ? IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      image: DecorationImage(
                        image: const AssetImage(AppAssets.foodPatternLight),
                        repeat: ImageRepeat.repeat,
                        scale: 4,
                        opacity: patternOpacity.clamp(0.0, 1.0).toDouble(),
                      ),
                    ),
                  ),
                )
              : null,
        );
}
