import 'package:flutter/material.dart';

import '../../core/logout_helper.dart';
import '../../core/models/user_profile.dart';
import '../../core/route_names.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/profile_service.dart';
import '../../shared/app_header.dart';
import '../../core/app_gradients.dart';
import '../../core/app_typography.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/theme.dart';
import '../../shared/app_background.dart';
import '../../shared/app_decorated_card.dart';
import '../../shared/app_section_header.dart';
import '../../shared/app_loading.dart';
import '../../shared/app_error_state.dart';
import '../../core/models/image_config.dart';
import '../../shared/app_network_image.dart';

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
      body: AppBackground(
        variant: AppBackgroundVariant.abstractOverlay,
        overlayColor: AppTheme.primary,
        overlayOpacity: 0.10,

        child: SafeArea(
          child: _isLoading
              ? const AppLoading(
                  message: 'Memuat profilmu...',
                )
              : _errorMessage != null
                  ? _buildError()
                  : _profile == null
                      ? AppErrorState(
                          title: 'Profil Tidak Tersedia',
                          message:
                              'Informasi profil belum tersedia.',
                          onRetry: _loadProfile,
                        )
                      : _buildProfile(_profile!),
        ),
      ),
    );
  }
  
  // Tampilan utama halaman profil.
  Widget _buildProfile(UserProfile profile) {
    final isEmailVerified =
        AuthService.currentUser?.emailConfirmedAt != null;

    return RefreshIndicator(
      onRefresh: _loadProfile,

      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),

        padding: const EdgeInsets.all(
          AppSpacing.pagePadding,
        ),

        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 600,
            ),

            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.stretch,

              children: [
                // Hero profile card.
                _buildProfileHero(profile),

                const SizedBox(height: 16),

                // Ringkasan status akun.
                Row(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,

                  children: [
                    Expanded(
                      child: _accountStatusCard(
                        icon: isEmailVerified
                            ? Icons.verified_user_outlined
                            : Icons.mail_outline,
                        title: isEmailVerified
                            ? 'Terverifikasi'
                            : 'Belum Terverifikasi',
                        description: isEmailVerified
                            ? 'Email terkonfirmasi'
                            : 'Verifikasi emailmu',
                        variant: isEmailVerified
                            ? AppCardVariant.sage
                            : AppCardVariant.peach,
                        iconColor: isEmailVerified
                            ? AppTheme.success
                            : AppTheme.primary,
                      ),
                    ),

                    const SizedBox(width: 12),

                    Expanded(
                      child: _accountStatusCard(
                        icon: profile.profileCompleted
                            ? Icons.assignment_turned_in_outlined
                            : Icons.assignment_outlined,
                        title: profile.profileCompleted
                            ? 'Profil Lengkap'
                            : 'Belum Lengkap',
                        description: profile.profileCompleted
                            ? 'Data diri tersedia'
                            : 'Lengkapi data diri',
                        variant: AppCardVariant.peach,
                        iconColor: const Color(0xFF874C33),
                      ),
                    ),
                  ],
                ),

                const SizedBox(
                  height: AppSpacing.sectionGap,
                ),

                const AppSectionHeader(
                  title: 'Informasi Pribadi',
                  subtitle:
                      'Detail informasi akunmu.',
                ),

                const SizedBox(height: 12),

                AppDecoratedCard(
                  variant: AppCardVariant.white,
                  showBorder: true,
                  showShadow: true,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),

                  child: Column(
                    children: [
                      _infoTile(
                        icon: Icons.person_outline,
                        label: 'Nama Lengkap',
                        value: profile.nama,
                      ),

                      const Divider(height: 1),

                      _infoTile(
                        icon: Icons.alternate_email,
                        label: 'Username',
                        value: profile.username,
                      ),

                      const Divider(height: 1),

                      _infoTile(
                        icon: Icons.email_outlined,
                        label: 'Email',
                        value: profile.email,
                      ),

                      const Divider(height: 1),

                      _infoTile(
                        icon: Icons.badge_outlined,
                        label: 'Identitas',
                        value: profile.identityLabel,
                      ),

                      if (profile.isMahasiswa) ...[
                        const Divider(height: 1),

                        _infoTile(
                          icon: Icons.school_outlined,
                          label: 'NPM',
                          value: profile.npm,
                        ),
                      ],

                      const Divider(height: 1),

                      _infoTile(
                        icon: Icons.phone_outlined,
                        label: 'Nomor HP',
                        value: profile.nomorHp,
                      ),
                    ],
                  ),
                ),

                const SizedBox(
                  height: AppSpacing.sectionGap,
                ),

                FilledButton.icon(
                  onPressed: _openEditProfile,
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit Profil'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        AppSpacing.buttonRadius,
                      ),
                    ),
                  ),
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
                    foregroundColor: AppTheme.error,
                    side: const BorderSide(
                      color: AppTheme.error,
                    ),
                    minimumSize: const Size.fromHeight(52),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        AppSpacing.buttonRadius,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Hero card profil pengguna.
  Widget _buildProfileHero(UserProfile profile) {
    return AppDecoratedCard(
      variant: AppCardVariant.maroon,
      radius: AppSpacing.heroRadius,

      showAbstract: true,
      showShadow: true,

      overlayColor: Colors.white,
      overlayOpacity: 0.30,

      padding: const EdgeInsets.all(24),

      child: Column(
        children: [
          // Foto profil masih menggunakan placeholder.
          Container(
            padding: const EdgeInsets.all(4),

            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(
                  alpha: 0.65,
                ),
                width: 2,
              ),
            ),

            child: ClipOval(
              child: AppNetworkImage(
                path: profile.imageUrl,
                type: AppImageType.profile,
                width: 92,
                height: 92,
              ),
            ),
          ),

          const SizedBox(height: 16),

          Text(
            profile.displayName,
            textAlign: TextAlign.center,

            style: AppTypography.pageTitle.copyWith(
              color: Colors.white,
              fontSize: 23,
            ),
          ),

          if (profile.username != null &&
              profile.username!.isNotEmpty) ...[
            const SizedBox(height: 4),

            Text(
              '@${profile.username}',
              textAlign: TextAlign.center,

              style: AppTypography.body.copyWith(
                color: Colors.white70,
                fontSize: 13,
              ),
            ),
          ],

          const SizedBox(height: 14),

          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,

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
    );
  }

  // Kartu ringkasan status akun.
  Widget _accountStatusCard({
    required IconData icon,
    required String title,
    required String description,
    required AppCardVariant variant,
    required Color iconColor,
  }) {
    return AppDecoratedCard(
      variant: variant,

      radius: 18,
      padding: const EdgeInsets.all(14),

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          Container(
            width: 42,
            height: 42,

            decoration: BoxDecoration(
              color: Colors.white.withValues(
                alpha: 0.65,
              ),
              borderRadius: BorderRadius.circular(12),
            ),

            child: Icon(
              icon,
              color: iconColor,
              size: 24,
            ),
          ),

          const SizedBox(height: 12),

          Text(
            title,
            style: AppTypography.cardTitle.copyWith(
              color: AppTheme.textPrimary,
              fontSize: 13,
            ),
          ),

          const SizedBox(height: 4),

          Text(
            description,
            style: AppTypography.description.copyWith(
              color: AppTheme.textSecondary,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  // Badge identitas dan role pengguna.
  Widget _profileBadge(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 7,
      ),

      decoration: BoxDecoration(
        color: Colors.white.withValues(
          alpha: 0.16,
        ),

        borderRadius: BorderRadius.circular(20),

        border: Border.all(
          color: Colors.white.withValues(
            alpha: 0.24,
          ),
        ),
      ),

      child: Text(
        label,

        style: AppTypography.caption.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
  
  // Baris informasi pribadi.
  Widget _infoTile({
    required IconData icon,
    required String label,
    required String? value,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 13,
      ),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Container(
            width: 42,
            height: 42,

            decoration: BoxDecoration(
              gradient: AppGradients.blush,
              borderRadius: BorderRadius.circular(12),
            ),

            child: Icon(
              icon,
              color: AppTheme.primary,
              size: 21,
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,

              children: [
                Text(
                  label,
                  style: AppTypography.caption.copyWith(
                    color: AppTheme.textSecondary,
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  _displayValue(value),

                  style: AppTypography.body.copyWith(
                    color: AppTheme.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Tampilan ketika gagal memuat profil.
  Widget _buildError() {
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppErrorState(
              title: 'Gagal Memuat Profil',
              message: _errorMessage ??
                  'Periksa koneksi internetmu.',
              onRetry: _loadProfile,
            ),

            TextButton.icon(
              onPressed: () {
                LogoutHelper.confirmAndLogout(
                  context,
                );
              },
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Keluar Akun'),
            ),
          ],
        ),
      ),
    );
  }
}