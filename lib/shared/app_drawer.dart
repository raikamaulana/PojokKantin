import 'package:flutter/material.dart';

import '../core/route_guard.dart';
import '../core/models.dart';
import '../core/route_names.dart';
import '../core/theme.dart';
import '../core/logout_helper.dart';
import '../core/services/auth_service.dart';
import '../core/models/image_config.dart';
import '../core/notifiers/profile_notifier.dart';
import 'app_network_image.dart';

class AppDrawer extends StatefulWidget {
  // Dipertahankan sementara agar pemanggilan
  // AppDrawer(user: penjual/admin) tetap kompatibel.
  // Data dummy ini tidak digunakan lagi.
  final AppUser? user;

  const AppDrawer({super.key, this.user});

  @override
  State<AppDrawer> createState() => _AppDrawerState();
}

class _AppDrawerState extends State<AppDrawer> {
  Map<String, dynamic>? _profile;

  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    ProfileNotifier.revision.addListener(_onProfileChanged);
    _loadProfile();
  }

  void _onProfileChanged() {
    if (!mounted) {
      return;
    }
    _loadProfile();
  }

  @override
  void dispose() {
    ProfileNotifier.revision.removeListener(_onProfileChanged);
    super.dispose();
  }

  int _profileRequestId = 0;

  Future<void> _loadProfile() async {
    final requestId = ++_profileRequestId;
    final userId = AuthService.currentUser?.id;

    setState(() {
      _isLoading = true;
      _profile = null;
      _errorMessage = null;
    });

    try {
      final profile = await AuthService.getCurrentProfile();

      if (!mounted || requestId != _profileRequestId) {
        return;
      }

      if (userId == null ||
          AuthService.currentUser?.id != userId ||
          profile['id'] != userId) {
        throw StateError('Session pengguna telah berubah.');
      }

      setState(() {
        _profile = profile;
      });
    } catch (_) {
      if (!mounted || requestId != _profileRequestId) {
        return;
      }

      setState(() {
        _errorMessage = 'Gagal memuat profil.';
      });
    } finally {
      if (mounted && requestId == _profileRequestId) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _navigate(BuildContext context, String routeName) {
    final navigator = Navigator.of(context);

    final currentRoute = ModalRoute.of(context)?.settings.name;

    navigator.pop();

    if (currentRoute == routeName) {
      return;
    }

    navigator.pushNamed(routeName);
  }

  // Berpindah mode tanpa logout akun.
  void _switchMode(BuildContext context, String destination) {
    final navigator = Navigator.of(context);

    // Tutup Drawer.
    navigator.pop();

    // Bersihkan riwayat halaman mode sebelumnya.
    navigator.pushNamedAndRemoveUntil(destination, (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    final role = _profile?['role'] as String?;

    final isBuyer = role == 'user';
    final isSeller = role == 'penjual';
    final isAdmin = role == 'admin';

    // Ambil nama route halaman yang sedang dibuka.
    final currentRoute = ModalRoute.of(context)?.settings.name;

    // Penjual sedang berada di panel kantin.
    final isSellerMode =
        isSeller && RouteGuard.sellerRoutes.contains(currentRoute);

    // User selalu menggunakan mode pembeli.
    // Penjual dapat menggunakan mode pembeli
    // selama tidak berada di panel kantin.
    final isBuyerMode = isBuyer || (isSeller && !isSellerMode);

    return Drawer(
      backgroundColor: Colors.white,
      child: Column(
        children: [
          _buildHeader(),

          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    children: [
                      if (_errorMessage != null) ...[
                        Padding(
                          padding: const EdgeInsets.all(20),
                          child: Text(_errorMessage!),
                        ),
                        TextButton(
                          onPressed: _loadProfile,
                          child: const Text('Coba Lagi'),
                        ),
                      ],

                      if (isBuyer || isSeller || isAdmin)
                        _menuTile(
                          icon: Icons.person_outline_rounded,
                          title: 'Profil Saya',
                          onTap: () => _navigate(context, AppRoutes.profil),
                        ),

                      // Mode pembeli.
                      if (isBuyerMode) ...[
                        _sectionLabel('BERANDA'),

                        _menuTile(
                          icon: Icons.home_outlined,
                          title: 'Beranda Utama',
                          onTap: () => _navigate(context, AppRoutes.home),
                        ),

                        _menuTile(
                          icon: Icons.receipt_long_outlined,
                          title: 'Pesanan Saya',
                          onTap: () => _navigate(context, AppRoutes.pesanan),
                        ),

                        _menuTile(
                          icon: Icons.shopping_cart_outlined,
                          title: 'Keranjang',
                          onTap: () => _navigate(context, AppRoutes.keranjang),
                        ),

                        _sectionLabel('LAYANAN KANTIN'),

                        if (isBuyer) ...[
                          _menuTile(
                            icon: Icons.history_rounded,
                            title: 'Riwayat Permintaan',
                            onTap: () => _navigate(
                              context,
                              AppRoutes.kantinStatusRequests,
                            ),
                          ),
                          _menuTile(
                            icon: Icons.history_rounded,
                            title: 'Riwayat Kantin',
                            subtitle: 'Kantin yang pernah kamu kelola',
                            onTap: () =>
                                _navigate(context, AppRoutes.kantinHistory),
                          ),
                        ],

                        // Hanya user yang dapat mengajukan kantin.
                        if (isBuyer)
                          _menuTile(
                            icon: Icons.storefront_outlined,
                            title: 'Daftar Jadi Penjual',
                            subtitle: 'Mulai berjualan di Pojok Kantin',
                            onTap: () =>
                                _navigate(context, AppRoutes.kantinDaftar),
                          ),

                        // Penjual dapat masuk ke panel kantin.
                        if (isSeller)
                          _menuTile(
                            icon: Icons.dashboard_outlined,
                            title: 'Masuk Panel Penjual',
                            subtitle: 'Kelola kantin dan pesanan',
                            onTap: () =>
                                _switchMode(context, AppRoutes.kantinDashboard),
                          ),
                      ],

                      // Mode penjual.
                      if (isSellerMode) ...[
                        _sectionLabel('PANEL PENJUAL'),

                        _menuTile(
                          icon: Icons.dashboard_outlined,
                          title: 'Dashboard Kantin',
                          onTap: () =>
                              _navigate(context, AppRoutes.kantinDashboard),
                        ),

                        _menuTile(
                          icon: Icons.restaurant_menu_outlined,
                          title: 'Kelola Menu',
                          onTap: () => _navigate(context, AppRoutes.kantinMenu),
                        ),

                        _menuTile(
                          icon: Icons.receipt_long_outlined,
                          title: 'Pesanan Masuk',
                          onTap: () =>
                              _navigate(context, AppRoutes.kantinPesanan),
                        ),

                        _menuTile(
                          icon: Icons.storefront_outlined,
                          title: 'Profil Kantin',
                          onTap: () =>
                              _navigate(context, AppRoutes.kantinProfil),
                        ),

                        const Divider(),

                        _sectionLabel('LAYANAN ADMINISTRASI'),

                        _menuTile(
                          icon: Icons.assignment_outlined,
                          title: 'Riwayat Permintaan',
                          onTap: () => _navigate(
                            context,
                            AppRoutes.kantinStatusRequests,
                          ),
                        ),
                        _menuTile(
                          icon: Icons.history_rounded,
                          title: 'Riwayat Kantin',
                          onTap: () =>
                              _navigate(context, AppRoutes.kantinHistory),
                        ),

                        const Divider(),

                        _menuTile(
                          icon: Icons.arrow_back_rounded,
                          title: 'Kembali ke Beranda',
                          subtitle: 'Beralih ke mode pembeli',
                          onTap: () => _switchMode(context, AppRoutes.home),
                        ),
                      ],
                      // Menu admin.
                      if (isAdmin) ...[
                        _sectionLabel('ADMIN'),
                        _menuTile(
                          icon: Icons.dashboard_outlined,
                          title: 'Dashboard Admin',
                          onTap: () {
                            if (currentRoute == AppRoutes.adminDashboard) {
                              Navigator.pop(context);
                            } else {
                              _switchMode(context, AppRoutes.adminDashboard);
                            }
                          },
                        ),
                        _menuTile(
                          icon: Icons.fact_check_outlined,
                          title: 'Pengajuan Kantin',
                          onTap: () =>
                              _navigate(context, AppRoutes.adminPengajuan),
                        ),
                        _menuTile(
                          icon: Icons.assignment_outlined,
                          title: 'Permintaan Perubahan Status',
                          onTap: () =>
                              _navigate(context, AppRoutes.adminStatusRequests),
                        ),
                        _menuTile(
                          icon: Icons.storefront_outlined,
                          title: 'Daftar Kantin',
                          onTap: () =>
                              _navigate(context, AppRoutes.adminKantin),
                        ),
                        _menuTile(
                          icon: Icons.map_outlined,
                          title: 'Kelola Lokasi Kantin',
                          onTap: () =>
                              _navigate(context, AppRoutes.adminLokasi),
                        ),
                        _sectionLabel('TRANSAKSI'),
                        _menuTile(
                          icon: Icons.receipt_long_outlined,
                          title: 'Monitoring Transaksi',
                          onTap: () =>
                              _navigate(context, AppRoutes.adminOrders),
                        ),
                      ],
                      const SizedBox(height: 12),
                      _sectionLabel('AKUN'),
                      _menuTile(
                        icon: Icons.logout_rounded,
                        title: 'Keluar Akun',
                        isLogout: true,
                        onTap: () {
                          LogoutHelper.confirmAndLogout(context);
                        },
                      ),
                    ],
                  ),
          ),
          // Footer aplikasi.
          Container(
            width: double.infinity,

            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: AppTheme.divider)),
            ),

            child: SafeArea(
              top: false,
              left: false,
              right: false,

              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),

                child: const Text(
                  'Pojok Kantin v1.0.0',
                  textAlign: TextAlign.center,

                  style: TextStyle(fontSize: 11, color: Color(0xFFAAAAAA)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    final nama = _profile?['nama'] as String? ?? '';
    final email =
        _profile?['email'] as String? ?? AuthService.currentUser?.email ?? '';
    final identitas = _profile?['identitas'] as String?;
    final role = _profile?['role'] as String?;
    final imagePath = _profile?['image_url'] as String?;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 20),
      color: AppTheme.primary,
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Pojok Kantin',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '— UNSIKA —',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 10,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ],
                ),

                IconButton(
                  onPressed: () {
                    Navigator.pop(context);
                  },
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                  tooltip: 'Tutup menu',
                ),
              ],
            ),

            const SizedBox(height: 22),

            Row(
              children: [
                ClipOval(
                  child: AppNetworkImage(
                    path: imagePath,
                    type: AppImageType.profile,
                    width: 54,
                    height: 54,
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        nama.isEmpty ? 'Pengguna' : nama,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 3),

                      Text(
                        email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 10,
                        ),
                      ),

                      const SizedBox(height: 7),

                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (identitas != null && identitas.isNotEmpty)
                            _profileBadge(_capitalize(identitas)),

                          if (role == 'penjual') _profileBadge('Penjual'),

                          if (role == 'admin') _profileBadge('Admin'),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _menuTile({
    required IconData icon,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
    bool isLogout = false,
  }) {
    final color = isLogout ? AppTheme.accent : AppTheme.primary;

    return InkWell(
      onTap: onTap,

      child: Container(
        constraints: const BoxConstraints(minHeight: 64),

        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),

        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,

              decoration: BoxDecoration(
                color: AppTheme.tint,
                borderRadius: BorderRadius.circular(12),
              ),

              child: Icon(icon, color: color, size: 22),
            ),

            const SizedBox(width: 12),

            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: isLogout ? AppTheme.accent : AppTheme.textPrimary,
                    ),
                  ),

                  if (subtitle != null) ...[
                    const SizedBox(height: 3),

                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),

            if (!isLogout) ...[
              const SizedBox(width: 8),

              const Icon(
                Icons.chevron_right_rounded,
                color: AppTheme.textSecondary,
                size: 20,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(String label) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: AppTheme.primary,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.8,
        ),
      ),
    );
  }

  Widget _profileBadge(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  String _capitalize(String value) {
    if (value.isEmpty) {
      return value;
    }

    return value[0].toUpperCase() + value.substring(1);
  }
}
