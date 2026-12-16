
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'route_names.dart';
import 'services/auth_service.dart';

class AuthSessionListener {
  AuthSessionListener._();

  static final navigatorKey =
      GlobalKey<NavigatorState>();

  static StreamSubscription<AuthState>? _subscription;

  static bool _isGooglePending = false;
  static bool _isRouting = false;

  // Dipanggil sebelum membuka Google OAuth.
  static void beginGoogleSignIn() {
    _isGooglePending = true;
  }

  // Dipanggil jika OAuth gagal dibuka atau dibatalkan.
  static void cancelGoogleSignIn() {
    _isGooglePending = false;
  }

  static void start() {
    if (_subscription != null) return;

    _subscription =
        AuthService.authStateChanges.listen(
      (state) {
        if (state.event == AuthChangeEvent.signedOut) {
          _isGooglePending = false;
          return;
        }

        if (state.event == AuthChangeEvent.signedIn &&
            state.session != null &&
            _isGooglePending) {
          unawaited(_handleGoogleSession());
        }
      },
      onError: (Object error) {
        if (!_isGooglePending) return;

        _isGooglePending = false;

        final context = navigatorKey.currentContext;

        if (context != null && context.mounted) {
          ScaffoldMessenger.maybeOf(context)
              ?.showSnackBar(
            const SnackBar(
              content: Text(
                'Google Sign-In belum berhasil. '
                'Silakan coba kembali.',
              ),
            ),
          );
        }
      },
    );
  }

  static Future<void> _handleGoogleSession() async {
    if (_isRouting || !_isGooglePending) return;

    final navigator = navigatorKey.currentState;

    if (navigator == null || !navigator.mounted) {
      return;
    }

    _isRouting = true;
    _isGooglePending = false;

    try {
      // Gunakan Splash sebagai satu pintu
      // pemeriksaan session dan profil.
      navigator.pushNamedAndRemoveUntil(
        AppRoutes.splash,
        (route) => false,
      );
    } finally {
      _isRouting = false;
    }
  }

  static void dispose() {
    _subscription?.cancel();
    _subscription = null;
    _isGooglePending = false;
  }
}