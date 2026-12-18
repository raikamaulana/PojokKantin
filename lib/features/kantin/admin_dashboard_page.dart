import 'package:flutter/material.dart';

import '../../core/app_gradients.dart';
import '../../core/app_typography.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/models/image_config.dart';
import '../../core/models/kantin_location.dart';
import '../../core/models/kantin_model.dart';
import '../../core/models/kantin_registration_status.dart';
import '../../core/models/user_profile.dart';
import '../../core/notifiers/profile_notifier.dart';
import '../../core/route_names.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/kantin_service.dart';
import '../../core/services/profile_service.dart';
import '../../core/services/kantin_location_service.dart';
import '../../core/services/kantin_management_service.dart';
import '../../core/theme.dart';
import '../../core/services/kantin_review_service.dart';
import '../../shared/app_background.dart';
import '../../shared/app_decorated_card.dart';
import '../../shared/app_drawer.dart';
import '../../shared/app_error_state.dart';
import '../../shared/app_header.dart';
import '../../shared/app_loading.dart';
import '../../shared/app_network_image.dart';
import '../../shared/app_section_header.dart';
import '../../shared/notification_bell.dart';

class AdminDashboardPage extends StatefulWidget {
  const AdminDashboardPage({super.key});

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<AdminDashboardPage> {
  _DashboardData? _data;
  bool _loading = true;
  String? _error;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    ProfileNotifier.revision.addListener(_onProfileChanged);
    KantinLocationService.revision.addListener(_onProfileChanged);
    KantinReviewService.revision.addListener(_onProfileChanged);
    KantinManagementService.revision.addListener(_onProfileChanged);
    _load();
  }

  @override
  void dispose() {
    ProfileNotifier.revision.removeListener(_onProfileChanged);
    KantinLocationService.revision.removeListener(_onProfileChanged);
    KantinReviewService.revision.removeListener(_onProfileChanged);
    KantinManagementService.revision.removeListener(_onProfileChanged);
    super.dispose();
  }

  void _onProfileChanged() {
    if (mounted) {
      _load();
    }
  }

  Future<void> _load() async {
    final requestId = ++_requestId;
    final userId = AuthService.currentUser?.id;
    setState(() {
      _loading = true;
      _error = null;
      if (_data?.profile.id != userId) {
        _data = null;
      }
    });
    try {
      final profile = await ProfileService.getMyProfile();
      if (!mounted || requestId != _requestId) {
        return;
      }
      if (userId == null ||
          profile.id != userId ||
          !profile.isAdmin ||
          AuthService.currentUser?.id != userId) {
        throw StateError('Akses admin tidak tersedia.');
      }
      final kantins = await KantinService.getAdminKantins();
      final slots = await KantinService.getSlots();
      if (!mounted || requestId != _requestId) {
        return;
      }
      if (AuthService.currentUser?.id != userId) {
        throw StateError('Session pengguna berubah.');
      }
      setState(() => _data = _DashboardData(profile, kantins, slots));
    } catch (error) {
      if (!mounted || requestId != _requestId) {
        return;
      }
      debugPrint('[AdminDashboard] ${error.runtimeType}');
      setState(() {
        _data = null;
        _error = 'Gagal memuat dashboard. Periksa koneksi dan hak akses akun.';
      });
    } finally {
      if (mounted && requestId == _requestId) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _open(String route) async {
    await Navigator.pushNamed(context, route);
    if (mounted) {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return Scaffold(
      appBar: AppHeader(
        title: const Text('Dashboard Admin'),
        actions: [NotificationBell(onReturn: _load)],
      ),
      drawer: const AppDrawer(),
      body: AppBackground(
        variant: AppBackgroundVariant.abstractOverlay,
        overlayOpacity: 0.10,
        child: SafeArea(
          child: data == null
              ? (_loading
                    ? const AppLoading(message: 'Memuat dashboard admin...')
                    : Center(
                        child: SingleChildScrollView(
                          child: AppErrorState(
                            message: _error ?? 'Dashboard belum tersedia.',
                            onRetry: _load,
                          ),
                        ),
                      ))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(AppSpacing.pagePadding),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 960),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _greeting(data.profile),
                            if (_loading) ...[
                              const SizedBox(height: 12),
                              const LinearProgressIndicator(),
                            ],
                            const SizedBox(height: 20),
                            _hero(data),
                            const SizedBox(height: 16),
                            _statistics(data),
                            const SizedBox(height: 16),
                            _capacity(data),
                            const SizedBox(height: AppSpacing.sectionGap),
                            const AppSectionHeader(
                              title: 'Manajemen Kantin',
                              subtitle: 'Akses data dan lokasi kantin kampus.',
                            ),
                            const SizedBox(height: 12),
                            _shortcut(
                              icon: Icons.fact_check_outlined,
                              title: 'Pengajuan Kantin',
                              subtitle: 'Lihat pengajuan calon penjual',
                              route: AppRoutes.adminPengajuan,
                            ),
                            const SizedBox(height: 10),
                            _shortcut(
                              icon: Icons.storefront_outlined,
                              title: 'Daftar Kantin',
                              subtitle: 'Lihat kantin terdaftar',
                              route: AppRoutes.adminKantin,
                            ),
                            const SizedBox(height: 10),
                            _shortcut(
                              icon: Icons.map_outlined,
                              title: 'Kelola Lokasi Kantin',
                              subtitle: 'Lihat zona dan slot kantin',
                              route: AppRoutes.adminLokasi,
                            ),
                            const SizedBox(height: 12),
                            _shortcut(
                              icon: Icons.assignment_outlined,
                              title: 'Permintaan Perubahan Status',
                              subtitle:
                                  'Kelola permintaan perubahan status kantin',
                              route: AppRoutes.adminStatusRequests,
                            ),
                            const SizedBox(height: AppSpacing.sectionGap),
                            const AppSectionHeader(
                              title: 'Manajemen Transaksi',
                              subtitle: 'Pantau pesanan dan pembayaran kantin.',
                            ),
                            const SizedBox(height: 12),
                            _shortcut(
                              icon: Icons.receipt_long_outlined,
                              title: 'Monitoring Transaksi',
                              subtitle:
                                  'Riwayat, pembayaran, pembatalan dan refund',
                              route: AppRoutes.adminOrders,
                            ),
                            const SizedBox(height: 16),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _greeting(UserProfile profile) => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Panel Administrator',
              style: AppTypography.caption.copyWith(
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Halo, ${profile.displayName}!',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.pageTitle,
            ),
            const SizedBox(height: 4),
            Text(
              'Kelola kantin belakang UNSIKA 1.',
              style: AppTypography.description.copyWith(
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(width: 12),
      Material(
        color: Colors.white,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _open(AppRoutes.profil),
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: ClipOval(
              child: AppNetworkImage(
                path: profile.imageUrl,
                type: AppImageType.profile,
                width: 52,
                height: 52,
              ),
            ),
          ),
        ),
      ),
    ],
  );

  Widget _hero(_DashboardData data) => AppDecoratedCard(
    variant: AppCardVariant.maroon,
    radius: AppSpacing.heroRadius,
    showAbstract: true,
    overlayOpacity: 0.30,
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Total Kantin Terdaftar',
                style: AppTypography.body.copyWith(color: Colors.white),
              ),
              const SizedBox(height: 6),
              Text(
                '${data.registered}',
                style: AppTypography.statistic.copyWith(
                  color: Colors.white,
                  fontSize: 42,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Termasuk kantin nonaktif sementara',
                style: AppTypography.caption.copyWith(color: Colors.white70),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        const Icon(Icons.storefront_outlined, color: Colors.white70, size: 46),
      ],
    ),
  );

  Widget _statistics(_DashboardData data) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth >= 760
          ? 4
          : (constraints.maxWidth >= 280 ? 2 : 1);
      const gap = 12.0;
      final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          SizedBox(
            width: width,
            child: _stat(
              'Menunggu Persetujuan',
              data.pending,
              Icons.pending_actions_outlined,
              AppCardVariant.peach,
              const Color(0xFF835022),
            ),
          ),
          SizedBox(
            width: width,
            child: _stat(
              'Sedang Buka',
              data.open,
              Icons.storefront_outlined,
              AppCardVariant.sage,
              const Color(0xFF315E3B),
            ),
          ),
          SizedBox(
            width: width,
            child: _stat(
              'Nonaktif Sementara',
              data.suspended,
              Icons.pause_circle_outline,
              AppCardVariant.blush,
              AppTheme.primary,
            ),
          ),
          SizedBox(
            width: width,
            child: _stat(
              'Slot Tersedia',
              data.available,
              Icons.location_on_outlined,
              AppCardVariant.lavender,
              const Color(0xFF634780),
            ),
          ),
        ],
      );
    },
  );

  Widget _stat(
    String label,
    int count,
    IconData icon,
    AppCardVariant variant,
    Color color,
  ) => AppDecoratedCard(
    variant: variant,
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color, size: 24),
        const SizedBox(height: 8),
        Text('$count', style: AppTypography.statistic.copyWith(color: color)),
        const SizedBox(height: 4),
        Text(label, style: AppTypography.caption.copyWith(color: color)),
      ],
    ),
  );

  Widget _capacity(_DashboardData data) {
    final ratio = data.active == 0
        ? 0.0
        : (data.occupied / data.active).clamp(0.0, 1.0).toDouble();
    return AppDecoratedCard(
      showBorder: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.map_outlined, color: AppTheme.primary, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Slot Lokasi Aktif',
                      style: AppTypography.cardTitle,
                    ),
                    Text(
                      'Kapasitas lokasi kantin',
                      style: AppTypography.caption.copyWith(
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${data.active}',
                style: AppTypography.statistic.copyWith(
                  color: AppTheme.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              backgroundColor: AppTheme.tint,
              color: AppTheme.primary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            data.active == 0
                ? 'Belum ada slot aktif.'
                : '${data.occupied} dari ${data.active} slot ditempati atau dibooking.',
            style: AppTypography.caption.copyWith(
              color: AppTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _shortcut({
    required IconData icon,
    required String title,
    required String subtitle,
    required String route,
  }) => AppDecoratedCard(
    showBorder: true,
    padding: const EdgeInsets.all(14),
    onTap: () => _open(route),
    child: Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: AppTheme.tint,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: AppTheme.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppTypography.cardTitle),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: AppTypography.caption.copyWith(
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const Icon(Icons.chevron_right_rounded, color: AppTheme.primary),
      ],
    ),
  );
}

class _DashboardData {
  final UserProfile profile;
  final List<KantinModel> kantins;
  final List<KantinSlot> slots;

  const _DashboardData(this.profile, this.kantins, this.slots);

  int get registered => kantins
      .where(
        (k) => k.isApproved || k.status == KantinRegistrationStatus.suspended,
      )
      .length;
  int get pending =>
      kantins.where((k) => k.status == KantinRegistrationStatus.pending).length;
  int get open => kantins.where((k) => k.isOperationallyOpen).length;
  int get suspended => kantins
      .where((k) => k.status == KantinRegistrationStatus.suspended)
      .length;
  int get active => slots.where((s) => s.isActive).length;
  int get available => slots.where((s) => s.isAvailable).length;
  int get occupied => slots
      .where(
        (s) =>
            s.isActive &&
            (s.status == KantinSlotStatus.terisi ||
                s.status == KantinSlotStatus.pengajuan ||
                s.status == KantinSlotStatus.suspended),
      )
      .length;
}
