import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_gradients.dart';
import '../core/app_typography.dart';
import '../core/constants/app_assets.dart';
import '../core/theme.dart';
import 'app_background.dart';
import 'auth_visuals.dart';
import 'pojok_kantin_logo.dart';

const _entryGradient = LinearGradient(
  begin: Alignment.centerLeft,
  end: Alignment.centerRight,
  colors: [AppTheme.deepMaroon, AppTheme.primary, Color(0xFFAA263D)],
);

const _entryOverlayStyle = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
  systemNavigationBarColor: AppTheme.warmCream,
  systemNavigationBarIconBrightness: Brightness.dark,
);

/// The white logo artwork replaces the previous text-only wordmark.
class AuthWordmark extends StatelessWidget {
  const AuthWordmark({super.key, this.size = 116});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Center(child: PojokKantinLogo(size: size));
  }
}

/// Standalone back control; not an AppBar.
class AuthBackButton extends StatelessWidget {
  const AuthBackButton({
    super.key,
    required this.onPressed,
    required this.tooltip,
  });

  final VoidCallback? onPressed;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        style: IconButton.styleFrom(
          foregroundColor: Colors.white,
          disabledForegroundColor: Colors.white38,
          backgroundColor: Colors.white.withValues(alpha: 0.10),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.55)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          minimumSize: const Size(44, 44),
        ),
        icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
      ),
    );
  }
}

/// Gradient header uses the existing 9:16 transparent soft abstract decoration.
class AuthEntryHero extends StatelessWidget {
  const AuthEntryHero({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(22, 12, 22, 24),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: _entryGradient),
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: Image.asset(
                AppAssets.abstractOverlayPortrait,
                fit: BoxFit.cover,
                alignment: Alignment.topRight,
                color: Colors.white.withValues(alpha: 0.17),
                colorBlendMode: BlendMode.srcIn,
              ),
            ),
          ),
          Padding(padding: padding, child: child),
        ],
      ),
    );
  }
}

/// Fixed cream/abstract background + scrolling header and form.
/// Only the foreground viewport responds to keyboard insets.
class AuthEntryViewport extends StatelessWidget {
  const AuthEntryViewport({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final statusHeight = MediaQuery.paddingOf(context).top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _entryOverlayStyle,
      child: AppBackground(
        variant: AppBackgroundVariant.abstractOverlay,
        gradient: AppGradients.pageBackground,
        overlayColor: AppTheme.primary,
        overlayOpacity: 0.08,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (statusHeight > 0)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: statusHeight,
                child: const ColoredBox(color: AppTheme.deepMaroon),
              ),
            SafeArea(
              child: Padding(
                padding: EdgeInsets.only(bottom: keyboard),
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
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

/// Both login and registration use a single elevated white form panel.
class AuthEntryLayout extends StatelessWidget {
  const AuthEntryLayout({
    super.key,
    required this.title,
    required this.description,
    required this.onBack,
    required this.backTooltip,
    required this.form,
  });

  final String title;
  final String description;
  final VoidCallback? onBack;
  final String backTooltip;
  final Widget form;

  @override
  Widget build(BuildContext context) {
    return AuthEntryViewport(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthEntryHero(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AuthBackButton(onPressed: onBack, tooltip: backTooltip),
                    const SizedBox(height: 10),
                    const AuthWordmark(),
                    const SizedBox(height: 24),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: AppTypography.hero.copyWith(
                        color: Colors.white,
                        fontSize: 25,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      description,
                      textAlign: TextAlign.center,
                      style: AppTypography.body.copyWith(
                        color: Colors.white.withValues(alpha: 0.92),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AuthEntryPanel(child: AuthFormCard(child: form)),
        ],
      ),
    );
  }
}

/// The upper strip sits behind the rounded panel, creating the overlap
/// without translating interactive widgets outside their hit-test bounds.
class AuthEntryPanel extends StatelessWidget {
  const AuthEntryPanel({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 76,
          child: DecoratedBox(
            decoration: BoxDecoration(gradient: _entryGradient),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: SizedBox(width: double.infinity, child: child),
            ),
          ),
        ),
      ],
    );
  }
}

class AuthEmailDivider extends StatelessWidget {
  const AuthEmailDivider({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Divider(color: AppTheme.divider)),
        Flexible(
          flex: 4,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: AppTypography.description.copyWith(
                color: AppTheme.textSecondary,
              ),
            ),
          ),
        ),
        const Expanded(child: Divider(color: AppTheme.divider)),
      ],
    );
  }
}

class AuthSwitchAction extends StatelessWidget {
  const AuthSwitchAction({
    super.key,
    required this.prompt,
    required this.label,
    required this.onPressed,
  });

  final String prompt;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          prompt,
          style: AppTypography.description.copyWith(color: AppTheme.textSecondary),
        ),
        TextButton(
          onPressed: onPressed,
          style: TextButton.styleFrom(
            foregroundColor: AppTheme.primary,
            minimumSize: const Size(48, 44),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            textStyle: AppTypography.button,
          ),
          child: Text(label),
        ),
      ],
    );
  }
}
