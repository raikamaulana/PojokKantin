import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_gradients.dart';
import '../core/app_typography.dart';
import '../core/theme.dart';
import 'app_background.dart';
import 'app_decorated_card.dart';
import 'pojok_kantin_logo.dart';

/// Background stays full-height while only the foreground avoids the keyboard.
class AuthViewport extends StatelessWidget {
  const AuthViewport({
    super.key,
    required this.child,
    this.dark = false,
    this.centerContent = false,
    this.padding = const EdgeInsets.fromLTRB(20, 20, 20, 24),
  });

  final Widget child;
  final bool dark;
  final bool centerContent;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: AppBackground(
        variant: AppBackgroundVariant.abstractOverlay,
        gradient: dark ? AppGradients.maroon : AppGradients.pageBackground,
        overlayColor: dark ? Colors.white : AppTheme.primary,
        overlayOpacity: dark ? 0.15 : 0.08,
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.only(bottom: keyboard),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final minHeight = (constraints.maxHeight - padding.vertical)
                    .clamp(0.0, double.infinity)
                    .toDouble();
                return SingleChildScrollView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: padding,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: 480,
                        minHeight: centerContent ? minHeight : 0,
                      ),
                      child: Column(
                        mainAxisAlignment: centerContent
                            ? MainAxisAlignment.center
                            : MainAxisAlignment.start,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [child],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class AuthBrandMark extends StatelessWidget {
  const AuthBrandMark({super.key, this.dark = false, this.large = false});

  final bool dark;
  final bool large;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: PojokKantinLogo(
        size: large ? 176 : 116,
        onDarkBackground: dark,
      ),
    );
  }
}

/// Compact introduction card built from the same transparent overlay as home.
class AuthFormIntro extends StatelessWidget {
  const AuthFormIntro({
    super.key,
    required this.title,
    required this.description,
    required this.icon,
  });

  final String title;
  final String description;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return AppDecoratedCard(
      variant: AppCardVariant.maroon,
      radius: 24,
      showAbstract: true,
      overlayOpacity: 0.19,
      padding: const EdgeInsets.all(20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.17),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: Colors.white, size: 25),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.hero.copyWith(
                    fontSize: 23,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  description,
                  style: AppTypography.body.copyWith(
                    fontSize: 13,
                    color: Colors.white.withValues(alpha: 0.92),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AuthFormCard extends StatelessWidget {
  const AuthFormCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.divider),
        boxShadow: [
          BoxShadow(
            color: AppTheme.deepMaroon.withValues(alpha: 0.06),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Theme(
        data: Theme.of(context).copyWith(
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(50),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          inputDecorationTheme: Theme.of(context).inputDecorationTheme.copyWith(
            filled: true,
            fillColor: AppTheme.background,
            prefixIconColor: AppTheme.primary,
            suffixIconColor: AppTheme.textSecondary,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 16,
            ),
          ),
        ),
        child: child,
      ),
    );
  }
}

class AuthDivider extends StatelessWidget {
  const AuthDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        Expanded(child: Divider()),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 12),
          child: Text('atau', style: TextStyle(color: AppTheme.textSecondary)),
        ),
        Expanded(child: Divider()),
      ],
    );
  }
}
