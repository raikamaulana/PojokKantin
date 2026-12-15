import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/route_guard.dart';
import '../core/route_names.dart';
import '../core/session_router.dart';
import '../core/services/auth_service.dart';

class ProtectedRoute extends StatefulWidget {
  final String routeName;
  final WidgetBuilder pageBuilder;

  const ProtectedRoute({
    super.key,
    required this.routeName,
    required this.pageBuilder,
  });

  @override
  State<ProtectedRoute> createState() =>
      _ProtectedRouteState();
}

class _ProtectedRouteState extends State<ProtectedRoute> {
  Map<String, dynamic>? _profile;

  bool _isLoading = true;
  bool _isChecking = false;

  String? _errorMessage;

  StreamSubscription<AuthState>? _authSubscription;

  @override
  void initState() {
    super.initState();

    _authSubscription =
        AuthService.authStateChanges.listen(
      (state) {
        if (!mounted) return;

        if (state.event == AuthChangeEvent.signedOut) {
          setState(() {
            _profile = null;
            _isLoading = false;
            _errorMessage = null;
          });
        }
      },
      onError: (Object error) {
        // Kesalahan jaringan sementara tidak
        // otomatis menghapus session pengguna.
      },
    );

    _checkAccess();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  Future<void> _checkAccess() async {
    if (_isChecking) return;

    setState(() {
      _isChecking = true;
      _isLoading = true;
      _profile = null;
      _errorMessage = null;
    });

    try {
      final hasSession =
          await AuthService.restoreSession();

      if (!mounted) return;

      if (!hasSession) return;

      final userId = AuthService.currentUser?.id;

      final profile =
          await AuthService.getCurrentProfile();

      if (!mounted) return;

      // Pastikan akun tidak berubah saat request.
      if (!AuthService.isLoggedIn ||
          AuthService.currentUser?.id != userId) {
        return;
      }

      setState(() {
        _profile = profile;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _errorMessage =
            'Gagal memeriksa hak akses. '
            'Periksa koneksi internet.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isChecking = false;
        });
      }
    }
  }

  void _goTo(String destination) {
    Navigator.pushNamedAndRemoveUntil(
      context,
      destination,
      (route) => false,
    );
  }

  String _safeDestination(
    Map<String, dynamic> profile,
  ) {
    try {
      return SessionRouter.resolve(profile);
    } catch (_) {
      return AppRoutes.login;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (!AuthService.isLoggedIn) {
      return _buildNotice(
        icon: Icons.lock_outline,
        title: 'Login Diperlukan',
        message: 'Silakan login untuk mengakses halaman ini.',
        buttonText: 'Masuk',
        onPressed: () => _goTo(AppRoutes.login),
      );
    }

    if (_errorMessage != null) {
      return _buildNotice(
        icon: Icons.cloud_off_outlined,
        title: 'Gagal Memuat Halaman',
        message: _errorMessage!,
        buttonText: 'Coba Lagi',
        onPressed: _checkAccess,
      );
    }

    final profile = _profile;

    if (profile == null) {
      return _buildNotice(
        icon: Icons.person_off_outlined,
        title: 'Profil Tidak Tersedia',
        message: 'Silakan kembali dan masuk ulang.',
        buttonText: 'Kembali ke Login',
        onPressed: () => _goTo(AppRoutes.login),
      );
    }

    if (!RouteGuard.canAccess(
      widget.routeName,
      profile,
    )) {
      return _buildNotice(
        icon: Icons.gpp_bad_outlined,
        title: 'Akses Ditolak',
        message:
            'Akun kamu tidak memiliki izin '
            'untuk membuka halaman ini.',
        buttonText: 'Kembali',
        onPressed: () {
          _goTo(_safeDestination(profile));
        },
      );
    }

    // Halaman asli baru dibuat setelah
    // pemeriksaan hak akses berhasil.
    return widget.pageBuilder(context);
  }

  Widget _buildNotice({
    required IconData icon,
    required String title,
    required String message,
    required String buttonText,
    required VoidCallback onPressed,
  }) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pojok Kantin'),
        automaticallyImplyLeading: false,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 72,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: 20),
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: onPressed,
                child: Text(buttonText),
              ),
            ],
          ),
        ),
      ),
    );
  }
}