import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/route_names.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/profile_service.dart';
import '../../shared/app_text_field.dart';

class DataDiriPage extends StatefulWidget {
  const DataDiriPage({super.key});

  @override
  State<DataDiriPage> createState() => _DataDiriPageState();
}

class _DataDiriPageState extends State<DataDiriPage> {
  final _formKey = GlobalKey<FormState>();

  final _namaController = TextEditingController();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _npmController = TextEditingController();
  final _nomorHpController = TextEditingController();

  String? _identitas;

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isLoggingOut = false;
  bool _isPegawaiUnsika = false;
  bool _isMahasiswa = false;
  bool _invalidNpm = false;

  String? _loadError;

  bool get _isBusy => _isLoading || _isSaving || _isLoggingOut;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _namaController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _npmController.dispose();
    _nomorHpController.dispose();

    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  // Memuat profil dari Supabase.
  Future<void> _loadProfile() async {
    if (!AuthService.isLoggedIn) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;

        Navigator.pushNamedAndRemoveUntil(
          context,
          AppRoutes.login,
          (route) => false,
        );
      });

      return;
    }

    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      final profile = await AuthService.getCurrentProfile();

      if (!mounted) return;

      // Pengguna yang sudah lengkap tidak perlu
      // mengisi ulang halaman Data Diri.
      final role = profile['role'] as String;

      if (role == 'admin' || profile['profile_completed'] == true) {
        _navigateByRole(role);
        return;
      }

      final email = (profile['email'] as String? ?? '').trim().toLowerCase();

      final domain = email.split('@').last;

      setState(() {
        _namaController.text = profile['nama'] as String? ?? '';

        _usernameController.text = profile['username'] as String? ?? '';

        _emailController.text = email;

        _npmController.text = profile['npm'] as String? ?? '';

        _nomorHpController.text = profile['no_hp'] as String? ?? '';

        _isMahasiswa = domain == 'student.unsika.ac.id';

        _isPegawaiUnsika =
            !_isMahasiswa &&
            (domain == 'unsika.ac.id' || domain.endsWith('.unsika.ac.id'));

        // Identitas mengikuti aturan database.
        if (_isMahasiswa) {
          _invalidNpm = !RegExp(r'^[0-9]{13}$').hasMatch(_npmController.text);

          _identitas = _invalidNpm ? null : 'mahasiswa';
        } else if (_isPegawaiUnsika) {
          final savedIdentity = profile['identitas'] as String?;

          _identitas = savedIdentity == 'dosen' || savedIdentity == 'staf'
              ? savedIdentity
              : null;
        } else {
          _identitas = 'umum';
        }
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _loadError =
            'Gagal memuat data diri. '
            'Periksa koneksi internet.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _navigateByRole(String role) {
    String destination;

    switch (role) {
      case 'admin':
        destination = AppRoutes.adminPengajuan;
        break;

      case 'penjual':
        destination = AppRoutes.kantinDashboard;
        break;

      case 'user':
        destination = AppRoutes.home;
        break;

      default:
        _showMessage('Role pengguna tidak valid.');
        return;
    }

    Navigator.pushNamedAndRemoveUntil(context, destination, (route) => false);
  }

  // Menyimpan data diri ke Supabase.
  Future<void> _saveProfile() async {
    if (_isBusy) return;

    if (_invalidNpm) {
      _showMessage(
        'Email mahasiswa tidak memiliki NPM valid. '
        'Silakan hubungi admin.',
      );
      return;
    }

    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_identitas == null) {
      _showMessage('Silakan pilih identitas.');
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _isSaving = true;
    });

    try {
      final profile = await ProfileService.completeProfile(
        nama: _namaController.text,
        username: _usernameController.text,
        nomorHp: _nomorHpController.text,
        identitas: _identitas!,
      );

      if (!mounted) return;

      // Jangan masuk jika backend menyatakan
      // profil masih belum lengkap.
      if (profile['profile_completed'] != true) {
        _showMessage('Data diri belum memenuhi persyaratan.');
        return;
      }

      _showMessage('Data diri berhasil disimpan.');

      _navigateByRole(profile['role'] as String);
    } on PostgrestException catch (e) {
      if (!mounted) return;

      if (e.code == '23505') {
        _showMessage(
          'Username sudah digunakan. '
          'Silakan pilih username lain.',
        );
      } else if (e.code == '23514') {
        _showMessage('Format data diri tidak sesuai.');
      } else {
        _showMessage('Gagal menyimpan data diri. ${e.message}');
      }
    } catch (_) {
      if (!mounted) return;

      _showMessage(
        'Gagal menyimpan data diri. '
        'Periksa koneksi internet.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  // Logout jika pengguna belum ingin
  // melengkapi data diri.
  Future<void> _logout() async {
    if (_isBusy) return;

    setState(() {
      _isLoggingOut = true;
    });

    try {
      await AuthService.signOut();

      if (!mounted) return;

      Navigator.pushNamedAndRemoveUntil(
        context,
        AppRoutes.login,
        (route) => false,
      );
    } catch (_) {
      if (!mounted) return;

      _showMessage('Gagal keluar dari akun.');
    } finally {
      if (mounted) {
        setState(() {
          _isLoggingOut = false;
        });
      }
    }
  }

  String get _identityLabel {
    switch (_identitas) {
      case 'mahasiswa':
        return 'Mahasiswa';
      case 'dosen':
        return 'Dosen';
      case 'staf':
        return 'Staf';
      case 'umum':
        return 'Umum';
      default:
        return 'Belum ditentukan';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Data Diri'),
          automaticallyImplyLeading: false,
        ),

        body: SafeArea(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _loadError != null
              ? _buildError()
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Lengkapi Data Diri',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 8),

                        Text(
                          'Silakan lengkapi data '
                          'berikut untuk melanjutkan '
                          'ke aplikasi.',
                          style: theme.textTheme.bodyMedium,
                        ),

                        const SizedBox(height: 24),

                        // Nama lengkap.
                        AppTextField(
                          label: 'Nama Lengkap',
                          controller: _namaController,
                          enabled: !_isBusy,
                          prefixIcon: const Icon(Icons.person_outline),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Nama lengkap '
                                  'wajib diisi.';
                            }

                            return null;
                          },
                        ),

                        const SizedBox(height: 16),

                        // Email tidak dapat diubah.
                        TextFormField(
                          controller: _emailController,
                          readOnly: true,
                          decoration: const InputDecoration(
                            labelText: 'Email Terverifikasi',
                            prefixIcon: Icon(Icons.email_outlined),
                            suffixIcon: Icon(Icons.lock_outline),
                          ),
                        ),

                        const SizedBox(height: 16),

                        // Identitas dosen atau staf
                        // dapat dipilih pengguna.
                        if (_isPegawaiUnsika)
                          DropdownButtonFormField<String>(
                            value: _identitas,
                            decoration: const InputDecoration(
                              labelText: 'Identitas',
                              prefixIcon: Icon(Icons.badge_outlined),
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'dosen',
                                child: Text('Dosen'),
                              ),
                              DropdownMenuItem(
                                value: 'staf',
                                child: Text('Staf'),
                              ),
                            ],
                            onChanged: _isBusy
                                ? null
                                : (value) {
                                    setState(() {
                                      _identitas = value;
                                    });
                                  },
                            validator: (value) {
                              if (value == null) {
                                return 'Pilih identitas.';
                              }

                              return null;
                            },
                          )
                        else
                          InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Identitas',
                              prefixIcon: Icon(Icons.badge_outlined),
                              suffixIcon: Icon(Icons.lock_outline),
                            ),
                            child: Text(_identityLabel),
                          ),

                        // NPM hanya untuk mahasiswa.
                        if (_isMahasiswa) ...[
                          const SizedBox(height: 16),

                          TextFormField(
                            controller: _npmController,
                            readOnly: true,
                            decoration: const InputDecoration(
                              labelText: 'NPM',
                              prefixIcon: Icon(Icons.school_outlined),
                              suffixIcon: Icon(Icons.lock_outline),
                            ),
                          ),
                        ],

                        if (_invalidNpm) ...[
                          const SizedBox(height: 12),

                          Text(
                            'Email mahasiswa harus '
                            'memiliki NPM 13 digit. '
                            'Silakan hubungi admin.',
                            style: TextStyle(color: theme.colorScheme.error),
                          ),
                        ],

                        const SizedBox(height: 16),

                        // Username.
                        AppTextField(
                          label: 'Username',
                          hint: 'contoh: pengguna_01',
                          controller: _usernameController,
                          enabled: !_isBusy,
                          prefixIcon: const Icon(Icons.alternate_email),
                          validator: (value) {
                            final username = value?.trim().toLowerCase() ?? '';

                            if (username.isEmpty) {
                              return 'Username '
                                  'wajib diisi.';
                            }

                            if (!RegExp(
                              r'^[a-z0-9_]{3,30}$',
                            ).hasMatch(username)) {
                              return 'Gunakan 3–30 '
                                  'huruf, angka, '
                                  'atau underscore.';
                            }

                            return null;
                          },
                        ),

                        const SizedBox(height: 16),

                        // Nomor HP.
                        AppTextField(
                          label: 'Nomor HP',
                          hint: '08xxxxxxxxxx',
                          controller: _nomorHpController,
                          keyboardType: TextInputType.phone,
                          enabled: !_isBusy,
                          prefixIcon: const Icon(Icons.phone_outlined),
                          validator: (value) {
                            final phone = value?.trim() ?? '';

                            if (phone.isEmpty) {
                              return 'Nomor HP '
                                  'wajib diisi.';
                            }

                            if (!RegExp(r'^\+?[0-9]{10,15}$').hasMatch(phone)) {
                              return 'Nomor HP harus '
                                  'berisi 10–15 digit.';
                            }

                            return null;
                          },
                        ),

                        const SizedBox(height: 32),

                        // Tombol simpan.
                        FilledButton(
                          onPressed: _isBusy || _invalidNpm
                              ? null
                              : _saveProfile,
                          child: _isSaving
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text('Simpan & Masuk'),
                        ),

                        const SizedBox(height: 12),

                        OutlinedButton(
                          onPressed: _isBusy ? null : _logout,
                          child: const Text('Keluar dari Akun'),
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  // Tampilan ketika profil gagal dimuat.
  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined, size: 64),

            const SizedBox(height: 16),

            Text(_loadError!, textAlign: TextAlign.center),

            const SizedBox(height: 24),

            FilledButton(
              onPressed: _isBusy ? null : _loadProfile,
              child: const Text('Coba Lagi'),
            ),

            const SizedBox(height: 12),

            OutlinedButton(
              onPressed: _isBusy ? null : _logout,
              child: const Text('Keluar dari Akun'),
            ),
          ],
        ),
      ),
    );
  }
}
