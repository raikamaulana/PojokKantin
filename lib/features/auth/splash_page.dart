import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/session_router.dart';
import '../../core/services/auth_service.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/route_names.dart';

class SplashPage extends StatefulWidget {
  static Uri? startupUri;

  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}


class _SplashPageState extends State<SplashPage> {
  bool _isChecking = false;
  bool _hasNavigated = false;

  String? _errorMessage;

  StreamSubscription<AuthState>? _authSubscription;

  Map<String, String> _getCallbackParams() {
    final uri = SplashPage.startupUri;

    if (uri == null) return {};

    final params = <String, String>{
      ...uri.queryParameters,
    };

    // Sebagian callback menyimpan informasi
    // pada fragment URL.
    if (uri.fragment.contains('=')) {
      try {
        params.addAll(
          Uri.splitQueryString(uri.fragment),
        );
      } catch (_) {
        // Abaikan fragment yang bukan query string.
      }
    }
    return params;
  }

  bool get _isAuthCallback {
    final params = _getCallbackParams();
    return params.containsKey('code') ||
        params.containsKey('access_token') ||
        params.containsKey('error') ||
        params.containsKey('error_code');
  }

  bool get _hasCallbackError {
    final params = _getCallbackParams();
    return params.containsKey('error') ||
        params.containsKey('error_code');
  }

  @override
  void initState() {
    super.initState();

    _authSubscription =
        AuthService.authStateChanges.listen(
      (state) {
        if (!mounted || _hasNavigated) return;

        if (state.event == AuthChangeEvent.signedIn) {
          unawaited(_checkSession());
        }
      },
      onError: (Object error) {
        if (!mounted || _hasNavigated) return;

        setState(() {
          _errorMessage =
              'Session atau tautan Authentication '
              'tidak dapat diproses. Silakan coba lagi.';
        });
      },
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_checkSession());
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  void _navigate(String destination) {
    if (!mounted || _hasNavigated) return;

    _hasNavigated = true;

    Navigator.pushNamedAndRemoveUntil(
      context,
      destination,
      (route) => false,
    );
  }

  Future<void> _waitForCallbackSession() async {
    if (!_isAuthCallback || _hasCallbackError) {
      return;
    }

    final deadline = DateTime.now().add(
      const Duration(seconds: 15),
    );

    while (mounted &&
        !AuthService.isLoggedIn &&
        _errorMessage == null &&
        DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(
        const Duration(milliseconds: 250),
      );
    }
  }

  Future<void> _checkSession() async {
    if (_isChecking || _hasNavigated || !mounted) {
      return;
    }

    setState(() {
      _isChecking = true;
      _errorMessage = null;
    });

    try {
      // Pertahankan durasi minimum splash screen.
      await Future<void>.delayed(
        const Duration(seconds: 2),
      );

      if (!mounted) return;

      // Tangani callback yang membawa pesan kesalahan.
      if (_hasCallbackError) {
        SplashPage.startupUri = null;

        setState(() {
          _errorMessage =
              'Tautan Authentication tidak valid, '
              'kedaluwarsa, atau proses login dibatalkan. '
              'Silakan masuk kembali.';
        });

        return;
      }

      // Tunggu SDK menyelesaikan callback Google.
      await _waitForCallbackSession();

      if (!mounted) return;

      if (_errorMessage != null) {
        SplashPage.startupUri = null;
        return;
      }

      // Jangan menuju onboarding sebelum callback selesai.
      if (_isAuthCallback && !AuthService.isLoggedIn) {
        SplashPage.startupUri = null;

        setState(() {
          _errorMessage =
              'Session otomatis belum tersedia. '
              'Jika email sudah terverifikasi, '
              'silakan masuk menggunakan akunmu.';
        });

        return;
      }

      SplashPage.startupUri = null;

      final hadSession = AuthService.isLoggedIn;

      final hasSession =
          await AuthService.restoreSession();

      if (!mounted) return;

      if (!hasSession) {
        _navigate(
          hadSession
              ? AppRoutes.login
              : AppRoutes.onboarding,
        );
        return;
      }

      final profile =
          await AuthService.getCurrentProfile();

      if (!mounted) return;

      final destination =
          SessionRouter.resolve(profile);

      _navigate(destination);
    } on AuthException catch (e) {
      if (!mounted) return;

      if (e.code == 'refresh_token_not_found' ||
          e.code == 'refresh_token_already_used' ||
          e.code == 'session_not_found') {
        await _backToLogin();
      } else {
        setState(() {
          _errorMessage =
              'Session tidak dapat dipulihkan. '
              'Silakan coba lagi atau masuk ulang.';
        });
      }
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _errorMessage =
            'Gagal memuat akun. Periksa koneksi '
            'internet dan coba kembali.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isChecking = false;
        });
      }
    }
  }

  Future<void> _backToLogin() async {
    try {
      if (AuthService.isLoggedIn) {
        await AuthService.signOut();
      }

      if (!mounted) return;

      _navigate(AppRoutes.login);
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _errorMessage =
            'Gagal mengakhiri session. '
            'Silakan periksa koneksi dan coba lagi.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 110,
                  height: 110,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.storefront_rounded,
                    size: 100,
                    color: theme.colorScheme.primary,
                  ),
                ),

                const SizedBox(height: 32),

                Text(
                  'Pojok Kantin',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: theme.colorScheme.secondary,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),

                const SizedBox(height: 6),

                Text(
                  '-- UNSIKA --',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 20),

                SizedBox(
                  width: 180,
                  child: Divider(
                    thickness: 1,
                    color: theme.colorScheme.outlineVariant,
                  ),
                ),

                const SizedBox(height: 20),

                Text(
                  'Pre-Order Kantin Belakang UNSIKA',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                  ),
                ),

                const SizedBox(height: 40),
                
                if (_errorMessage == null) ...[
                  CircularProgressIndicator(
                    strokeWidth: 3,
                    color: theme.colorScheme.primary,
                  ),

                  const SizedBox(height: 16),

                  Text(
                    'Memuat aplikasi...',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(
                        alpha: 0.6,
                      ),
                    ),
                  ),
                ] else ...[
                  Icon(
                    Icons.cloud_off_outlined,
                    size: 40,
                    color: theme.colorScheme.error,
                  ),

                  const SizedBox(height: 16),

                  Text(
                    _errorMessage!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: theme.colorScheme.error,
                    ),
                  ),

                  const SizedBox(height: 20),

                  FilledButton(
                    onPressed: _isChecking ? null : _checkSession,
                    child: const Text('Coba Lagi'),
                  ),

                  const SizedBox(height: 8),

                  OutlinedButton(
                    onPressed: _isChecking ? null : _backToLogin,
                    child: const Text('Kembali ke Login'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
