import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart';

import '../../core/auth_session_listener.dart';
import '../../core/route_names.dart';
import '../../core/services/auth_service.dart';
import '../../shared/google_sign_in_button.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() =>
      _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();

  final _namaController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController =
      TextEditingController();

  bool _isLoading = false;
  bool _isGoogleLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool get _isBusy => _isLoading || _isGoogleLoading;

  @override
  void dispose() {
    _namaController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // Validasi format email.
  String? _validateEmail(String? value) {
    final email = value?.trim().toLowerCase() ?? '';

    if (email.isEmpty) {
      return 'Email wajib diisi.';
    }

    final emailPattern = RegExp(
      r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
    );

    if (!emailPattern.hasMatch(email)) {
      return 'Format email tidak valid.';
    }

    // Email mahasiswa harus memiliki NPM numerik.
    if (email.endsWith('@student.unsika.ac.id')) {
      final npm = email.split('@').first;

      if (!RegExp(r'^[0-9]{13}$').hasMatch(npm)) {
        return 'Email mahasiswa harus menggunakan NPM 13 digit.';
      }
    }

    return null;
  }

  // Proses pendaftaran.
  Future<void> _register() async {
    if (_isBusy) return;
    AuthSessionListener.cancelGoogleSignIn();

    if (!_formKey.currentState!.validate()) {
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _isLoading = true;
    });

    try {
      final response = await AuthService.signUp(
        nama: _namaController.text,
        email: _emailController.text,
        password: _passwordController.text,
      );

      // Jangan melanjutkan jika verifikasi email
      // ternyata dinonaktifkan pada server.
      if (response.session != null) {
        await AuthService.signOut();

        if (!mounted) return;

        _showMessage(
          'Konfigurasi verifikasi email tidak sesuai. '
          'Silakan hubungi admin.',
        );

        return;
      }

      if (!mounted) return;

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          return AlertDialog(
            icon: Icon(
              Icons.mark_email_unread_outlined,
              size: 48,
              color: Theme.of(dialogContext)
                  .colorScheme.primary,
            ),
            title: const Text('Verifikasi Email'),
            content: Text(
              'Permintaan pendaftaran telah diproses.\n\n'
              'Jika pendaftaran dapat dilakukan, '
              'tautan verifikasi akan dikirim ke:\n\n'
              '${_emailController.text.trim()}\n\n'
              'Periksa kotak masuk dan folder spam. '
              'Setelah email terverifikasi, '
              'silakan login.',
            ),
            actions: [
              FilledButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                },
                child: const Text('Kembali ke Login'),
              ),
            ],
          );
        },
      );

      if (!mounted) return;

      Navigator.pushNamedAndRemoveUntil(
        context,
        AppRoutes.login,
        (route) => false,
      );
    } on AuthException catch (e) {
      if (!mounted) return;

      switch (e.code) {
        case 'weak_password':
          _showMessage(
            'Password belum memenuhi persyaratan keamanan.',
          );
          break;

        case 'user_already_exists':
        case 'email_exists':
          _showMessage(
            'Pendaftaran tidak dapat dilanjutkan. '
            'Silakan coba login.',
          );
          break;

        case 'over_email_send_rate_limit':
        case 'over_request_rate_limit':
          _showMessage(
            'Terlalu banyak percobaan. '
            'Silakan coba kembali nanti.',
          );
          break;

        case 'email_address_not_authorized':
          _showMessage(
            'Alamat email belum diizinkan oleh '
            'layanan pengiriman email Supabase.',
          );
          break;

        case 'signup_disabled':
          _showMessage(
            'Pendaftaran akun sedang dinonaktifkan.',
          );
          break;

        default:
          _showMessage('Pendaftaran gagal. ${e.message}');
      }
    } catch (_) {
      if (!mounted) return;

      _showMessage(
        'Terjadi kesalahan saat mendaftar. '
        'Periksa koneksi internet dan coba kembali.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _registerWithGoogle() async {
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

    return PopScope(
      canPop: !_isBusy,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Register'),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 12),

                  Icon(
                    Icons.school_rounded,
                    size: 80,
                    color: theme.colorScheme.primary,
                  ),

                  const SizedBox(height: 20),

                  Text(
                    'Pojok Kantin',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineMedium
                        ?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    '-- UNSIKA --',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium
                        ?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),

                  const SizedBox(height: 24),

                  Text(
                    'Buat Akun Baru',
                    style: theme.textTheme.headlineSmall
                        ?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    'Daftar menggunakan email aktif. '
                    'Gunakan email UNSIKA untuk '
                    'identitas civitas akademika.',
                    style: theme.textTheme.bodyMedium,
                  ),

                  const SizedBox(height: 24),

                  // Nama lengkap.
                  TextFormField(
                    controller: _namaController,
                    enabled: !_isBusy,
                    textCapitalization:
                        TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: 'Nama Lengkap',
                      prefixIcon: const Icon(
                        Icons.person_outline,
                      ),
                      border: OutlineInputBorder(
                        borderRadius:
                            BorderRadius.circular(12),
                      ),
                    ),
                    validator: (value) {
                      if (value == null ||
                          value.trim().isEmpty) {
                        return 'Nama lengkap wajib diisi.';
                      }

                      return null;
                    },
                  ),

                  const SizedBox(height: 16),

                  // Email.
                  TextFormField(
                    controller: _emailController,
                    enabled: !_isBusy,
                    keyboardType:
                        TextInputType.emailAddress,
                    autocorrect: false,
                    decoration: InputDecoration(
                      labelText: 'Email',
                      prefixIcon: const Icon(
                        Icons.email_outlined,
                      ),
                      border: OutlineInputBorder(
                        borderRadius:
                            BorderRadius.circular(12),
                      ),
                    ),
                    validator: _validateEmail,
                  ),

                  const SizedBox(height: 16),

                  // Password.
                  TextFormField(
                    controller: _passwordController,
                    enabled: !_isBusy,
                    obscureText: _obscurePassword,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: InputDecoration(
                      labelText: 'Password',
                      helperText: 'Minimal 8 karakter',
                      prefixIcon: const Icon(
                        Icons.lock_outline,
                      ),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                        onPressed: () {
                          setState(() {
                            _obscurePassword =
                                !_obscurePassword;
                          });
                        },
                      ),
                      border: OutlineInputBorder(
                        borderRadius:
                            BorderRadius.circular(12),
                      ),
                    ),
                    validator: (value) {
                      if (value == null ||
                          value.isEmpty) {
                        return 'Password wajib diisi.';
                      }

                      if (value.length < 8) {
                        return 'Minimal 8 karakter.';
                      }

                      return null;
                    },
                  ),

                  const SizedBox(height: 16),

                  // Konfirmasi password.
                  TextFormField(
                    controller: _confirmPasswordController,
                    enabled: !_isBusy,
                    obscureText: _obscureConfirmPassword,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: InputDecoration(
                      labelText: 'Konfirmasi Password',
                      prefixIcon: const Icon(
                        Icons.lock_reset_outlined,
                      ),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureConfirmPassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                        onPressed: () {
                          setState(() {
                            _obscureConfirmPassword =
                                !_obscureConfirmPassword;
                          });
                        },
                      ),
                      border: OutlineInputBorder(
                        borderRadius:
                            BorderRadius.circular(12),
                      ),
                    ),
                    validator: (value) {
                      if (value == null ||
                          value.isEmpty) {
                        return 'Konfirmasi password wajib diisi.';
                      }

                      if (value !=
                          _passwordController.text) {
                        return 'Password tidak sama.';
                      }

                      return null;
                    },
                  ),

                  const SizedBox(height: 24),

                  FilledButton(
                    onPressed: _isBusy
                        ? null
                        : _register,
                    child: _isLoading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child:
                                CircularProgressIndicator(
                              strokeWidth: 2,
                            ),
                          )
                        : const Text('Daftar Akun'),
                  ),

                  const SizedBox(height: 12),

                  OutlinedButton(
                    onPressed: _isLoading
                        ? null
                        : () {
                            Navigator.pop(context);
                          },
                    child: const Text(
                      'Kembali ke Login',
                    ),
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
                    label: 'Daftar dengan Google',
                    onPressed: _isBusy ? null : _registerWithGoogle,
                    isLoading: _isGoogleLoading,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
