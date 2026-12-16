import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart';

import '../../core/auth_session_listener.dart';
import '../../core/session_router.dart';
import '../../core/services/auth_service.dart';
import 'package:flutter/material.dart';
import '../../core/route_names.dart';
import '../../shared/google_sign_in_button.dart';


class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() =>
      _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isLoading = false;
  bool _isGoogleLoading = false;
  bool _obscurePassword = true;

  bool get _isBusy => _isLoading || _isGoogleLoading;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _login() async {
    if (_isBusy) return;
    AuthSessionListener.cancelGoogleSignIn();

    final email = _emailController.text.trim();
    final password = _passwordController.text;

    // Validasi input.
    if (email.isEmpty || password.isEmpty) {
      _showMessage('Email dan password wajib diisi.');
      return;
    }

    final emailPattern = RegExp(
      r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
    );

    if (!emailPattern.hasMatch(email)) {
      _showMessage('Format email tidak valid.');
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _isLoading = true;
    });

    try {
      // Login ke Supabase Authentication.
      await AuthService.signIn(
        email: email,
        password: password,
      );

      // Ambil profil pengguna.
      final profile = await AuthService.getCurrentProfile();

      if (!mounted) return;
      final destination = SessionRouter.resolve(profile);

      Navigator.pushNamedAndRemoveUntil(
        context,
        destination,
        (route) => false,
      );
    } on AuthException catch (e) {
      if (!mounted) return;

      switch (e.code) {
        case 'invalid_credentials':
          _showMessage('Email atau password salah.');
          break;

        case 'email_not_confirmed':
          _showMessage(
            'Silakan verifikasi email terlebih dahulu.',
          );
          break;

        default:
          _showMessage('Login gagal. ${e.message}');
      }
    } catch (_) {
      if (!mounted) return;

      _showMessage(
        'Gagal memuat akun. Periksa koneksi '
        'internet dan coba kembali.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loginWithGoogle() async {
    if (_isBusy) return;

    FocusScope.of(context).unfocus();

    setState(() {
      _isGoogleLoading = true;
    });

    // Pada Web, callback diproses saat
    // aplikasi dimuat kembali.
    if (!kIsWeb) {
      AuthSessionListener.beginGoogleSignIn();
    }

    try {
      final launched =
          await AuthService.signInWithGoogle();

      if (!launched) {
        AuthSessionListener.cancelGoogleSignIn();

        if (!mounted) return;

        _showMessage(
          'Halaman Google Sign-In gagal dibuka.',
        );
      }
    } on UnsupportedError {
      AuthSessionListener.cancelGoogleSignIn();

      if (!mounted) return;

      _showMessage(
        'Google Sign-In belum tersedia '
        'pada platform ini.',
      );
    } on AuthException catch (e) {
      AuthSessionListener.cancelGoogleSignIn();

      if (!mounted) return;

      _showMessage(
        'Google Sign-In gagal. ${e.message}',
      );
    } catch (_) {
      AuthSessionListener.cancelGoogleSignIn();

      if (!mounted) return;

      _showMessage(
        'Gagal menghubungkan ke Google. '
        'Periksa koneksi internet.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isGoogleLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Login')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 20),

              Icon(
                Icons.storefront_rounded,
                size: 80,
                color: theme.colorScheme.primary,
              ),

              const SizedBox(height: 20),

              Text(
                'Pojok Kantin',
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 8),

              Text(
                '-- UNSIKA --',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),

              const SizedBox(height: 40),

              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                enabled: !_isBusy,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: 'Email',
                  prefixIcon: const Icon(Icons.email_outlined),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              TextField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                enabled: !_isBusy,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: 'Password',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: () {
                      setState(() {
                        _obscurePassword = !_obscurePassword;
                      });
                    },
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),

              const SizedBox(height: 30),

              FilledButton(
                onPressed: _isBusy ? null : _login,
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                        ),
                      )
                    : const Text('Masuk'),
              ),

              const SizedBox(height: 12),

              OutlinedButton(
                onPressed: _isBusy
                  ? null
                  : () {
                      Navigator.pushNamed(
                        context,
                        AppRoutes.register,
                      );
                    },
                child: const Text('Daftar Akun'),
              ),

              const SizedBox(height: 24),

              const Row(
                children: [
                  Expanded(child: Divider()),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Text('atau'),
                  ),
                  Expanded(child: Divider()),
                ],
              ),

              const SizedBox(height: 16),

              GoogleSignInButton(
                onPressed: _isBusy ? null : _loginWithGoogle,
                isLoading: _isGoogleLoading,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
