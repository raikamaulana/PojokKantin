
import 'package:flutter/material.dart';

import '../core/app_gradients.dart';
import '../core/app_typography.dart';
import '../core/theme.dart';

class AppEmptyState extends StatelessWidget {
  final IconData icon;

  final String title;
  final String description;

  final String? actionLabel;
  final VoidCallback? onAction;

  const AppEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),

        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 144,
              height: 144,

              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 130,
                    height: 130,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppTheme.tint,
                        width: 2,
                      ),
                    ),
                  ),

                  Container(
                    width: 108,
                    height: 108,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: AppGradients.blush,
                    ),

                    child: Icon(
                      icon,
                      size: 52,
                      color: AppTheme.primary,
                    ),
                  ),

                  Positioned(
                    top: 12,
                    right: 14,
                    child: _dot(
                      12,
                      AppTheme.peach,
                    ),
                  ),

                  Positioned(
                    bottom: 15,
                    left: 8,
                    child: _dot(
                      8,
                      AppTheme.accent,
                    ),
                  ),

                  const Positioned(
                    top: 22,
                    left: 2,
                    child: Icon(
                      Icons.auto_awesome_rounded,
                      size: 16,
                      color: AppTheme.accent,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTypography.pageTitle.copyWith(
                color: AppTheme.textPrimary,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              description,
              textAlign: TextAlign.center,
              style: AppTypography.body.copyWith(
                color: AppTheme.textSecondary,
              ),
            ),

            if (actionLabel != null &&
                onAction != null) ...[
              const SizedBox(height: 24),

              FilledButton(
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _dot(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
      ),
    );
  }
}
