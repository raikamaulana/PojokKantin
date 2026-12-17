import 'package:flutter/material.dart';

import '../../core/logout_helper.dart';
import '../../core/models/user_profile.dart';
import '../../core/route_names.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/profile_service.dart';
import '../../shared/app_header.dart';

class ProfilPage extends StatefulWidget {
  const ProfilPage({super.key});

  @override
  State<ProfilPage> createState() =>
      _ProfilPageState();
}

class _ProfilPageState extends State<ProfilPage> {
  UserProfile? _profile;

  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();

    _loadProfile();
  }

  // Mengambil data profil dari Supabase.
  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _profile = null;
    });

    try {
      final userId = AuthService.currentUser?.id;

      final profile =
          await ProfileService.getMyProfile();

      if (!mounted) return;

      // Pastikan akun tidak berubah ketika
      // permintaan profil sedang berlangsung.
      if (AuthService.currentUser?.id != userId) {
        setState(() {
          _errorMessage =
              'Session pengguna telah berubah.';
        });
        return;
      }

      setState(() {
        _profile = profile;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _errorMessage =
            'Gagal memuat profil. '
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

  // Membuka Edit Profil, kemudian mengambil
  // kembali data terbaru ketika halaman ditutup.
  Future<void> _openEditProfile() async {
    await Navigator.pushNamed(
      context,
      AppRoutes.profilEdit,
    );

    if (!mounted) return;

    await _loadProfile();
  }

  String _displayValue(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Belum diisi';
    }

    return value;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppHeader(
        title: const Text('Profil Saya'),
        actions: [
          IconButton(
            onPressed:
                _isLoading ? null : _loadProfile,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Muat ulang profil',
          ),
        ],
      ),

      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(),
              )
            : _errorMessage != null
                ? _buildError()
                : _profile == null
                    ? const Center(
                        child: Text(
                          'Profil tidak tersedia.',
                        ),
                      )
                    : _buildProfile(_profile!),
      ),
    );
  }

  // Tampilan utama halaman profil.
  Widget _buildProfile(UserProfile profile) {
    final theme = Theme.of(context);

    return RefreshIndicator(
      onRefresh: _loadProfile,
      child: SingleChildScrollView(
        physics:
            const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.stretch,
          children: [
            // Header profil.
            Column(
              children: [
                CircleAvatar(
                  radius: 50,
                  backgroundColor:
                      theme.colorScheme.primaryContainer,
                  child: Icon(
                    Icons.person_rounded,
                    size: 55,
                    color: theme.colorScheme.primary,
                  ),
                ),

                const SizedBox(height: 20),

                Text(
                  profile.displayName,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall
                      ?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),

                if (profile.username != null &&
                    profile.username!.isNotEmpty) ...[
                  const SizedBox(height: 6),

                  Text(
                    '@${profile.username}',
                    textAlign: TextAlign.center,
                    style:
                        theme.textTheme.bodyMedium?.copyWith(
                      color:
                          theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],

                const SizedBox(height: 6),

                Text(
                  _displayValue(profile.email),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),

                const SizedBox(height: 14),

                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    if (profile.identitas != null)
                      _profileBadge(
                        profile.identityLabel,
                      ),

                    if (profile.isPenjual ||
                        profile.isAdmin)
                      _profileBadge(
                        profile.roleLabel,
                      ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 30),

            Text(
              'Informasi Pribadi',
              style:
                  theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 12),

            // Informasi profil dari database.
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 8,
                ),
                child: Column(
                  children: [
                    _infoTile(
                      icon: Icons.person_outline,
                      label: 'Nama Lengkap',
                      value: profile.nama,
                    ),

                    const Divider(
                      indent: 16,
                      endIndent: 16,
                    ),

                    _infoTile(
                      icon: Icons.alternate_email,
                      label: 'Username',
                      value: profile.username,
                    ),

                    const Divider(
                      indent: 16,
                      endIndent: 16,
                    ),

                    _infoTile(
                      icon: Icons.email_outlined,
                      label: 'Email',
                      value: profile.email,
                    ),

                    const Divider(
                      indent: 16,
                      endIndent: 16,
                    ),

                    _infoTile(
                      icon: Icons.badge_outlined,
                      label: 'Identitas',
                      value: profile.identityLabel,
                    ),

                    // NPM hanya ditampilkan
                    // untuk mahasiswa.
                    if (profile.isMahasiswa) ...[
                      const Divider(
                        indent: 16,
                        endIndent: 16,
                      ),

                      _infoTile(
                        icon: Icons.school_outlined,
                        label: 'NPM',
                        value: profile.npm,
                      ),
                    ],

                    const Divider(
                      indent: 16,
                      endIndent: 16,
                    ),

                    _infoTile(
                      icon: Icons.phone_outlined,
                      label: 'Nomor HP',
                      value: profile.nomorHp,
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 30),

            FilledButton.icon(
              onPressed: _openEditProfile,
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Edit Profil'),
            ),

            const SizedBox(height: 12),

            OutlinedButton.icon(
              onPressed: () {
                LogoutHelper.confirmAndLogout(
                  context,
                );
              },
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Keluar Akun'),
              style: OutlinedButton.styleFrom(
                foregroundColor:
                    theme.colorScheme.error,
              ),
            ),

            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  // Badge identitas dan role pengguna.
  Widget _profileBadge(String label) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color:
              theme.colorScheme.onPrimaryContainer,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  // Komponen informasi pribadi.
  Widget _infoTile({
    required IconData icon,
    required String label,
    required String? value,
  }) {
    final theme = Theme.of(context);

    return ListTile(
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: theme.colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          icon,
          color: theme.colorScheme.primary,
          size: 22,
        ),
      ),

      title: Text(
        label,
        style: theme.textTheme.bodySmall,
      ),

      subtitle: Text(
        _displayValue(value),
        style: theme.textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  // Tampilan ketika gagal memuat profil.
  Widget _buildError() {
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_outlined,
              size: 64,
              color: theme.colorScheme.error,
            ),

            const SizedBox(height: 20),

            Text(
              'Gagal Memuat Profil',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),

            const SizedBox(height: 12),

            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 24),

            FilledButton(
              onPressed: _loadProfile,
              child: const Text('Coba Lagi'),
            ),

            const SizedBox(height: 12),

            OutlinedButton(
              onPressed: () {
                LogoutHelper.confirmAndLogout(
                  context,
                );
              },
              child: const Text('Keluar Akun'),
            ),
          ],
        ),
      ),
    );
  }
}