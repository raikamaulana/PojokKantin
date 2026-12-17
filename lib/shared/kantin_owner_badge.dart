import 'package:flutter/material.dart';
import '../core/app_typography.dart';
import '../core/theme.dart';

class KantinOwnerBadge extends StatelessWidget {
  const KantinOwnerBadge({super.key});

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: AppTheme.tint,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.verified_outlined,
            size: 15,
            color: AppTheme.primary,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              'Kantin Milikmu',
              style: AppTypography.caption.copyWith(
                color: AppTheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
