
import 'package:flutter/material.dart';

import '../core/app_typography.dart';
import '../core/theme.dart';

class AppSectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;

  final String? actionLabel;
  final VoidCallback? onAction;

  const AppSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppTypography.sectionTitle
                    .copyWith(
                  color: AppTheme.textPrimary,
                ),
              ),

              if (subtitle != null) ...[
                const SizedBox(height: 4),

                Text(
                  subtitle!,
                  style: AppTypography.description
                      .copyWith(
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),

        if (actionLabel != null &&
            onAction != null)
          TextButton(
            onPressed: onAction,

            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  actionLabel!,
                  style: AppTypography.caption
                      .copyWith(
                    color: AppTheme.primary,
                  ),
                ),

                const SizedBox(width: 4),

                const Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                ),
              ],
            ),
          ),
      ],
    );
  }
}
