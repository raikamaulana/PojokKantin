import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/app_gradients.dart';
import '../../core/app_typography.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/models/image_config.dart';
import '../../core/models/kantin_model.dart';
import '../../core/models/kantin_registration_status.dart';
import '../../core/models/user_profile.dart';
import '../../core/notifiers/profile_notifier.dart';
import '../../core/route_names.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/kantin_seller_service.dart';
import '../../core/services/menu_service.dart';
import '../../core/services/kantin_profile_service.dart';
import '../../core/theme.dart';
import '../../shared/app_background.dart';
import '../../shared/app_decorated_card.dart';
import '../../shared/app_drawer.dart';
import '../../shared/app_error_state.dart';
import '../../shared/app_header.dart';
import '../../shared/app_loading.dart';
import '../../shared/app_network_image.dart';
import '../../shared/kantin_bottom_nav.dart';
import '../../shared/notification_bell.dart';
import '../../shared/seller_activity_panel.dart';
import '../../shared/customer_service_banner.dart';

class KantinDashboardPage extends StatefulWidget {
  const KantinDashboardPage({super.key});

  @override
  State<KantinDashboardPage> createState() => _KantinDashboardPageState();
}

class _KantinDashboardPageState extends State<KantinDashboardPage>
    with WidgetsBindingObserver {
  final String? _owner = AuthService.currentUser?.id;
  SellerDashboardData? _data;
  bool _loading = true;
  bool _saving = false;
  String? _error;
  int _request = 0;
  Timer? _timer;
  StreamSubscription<dynamic>? _auth;

  bool get _sameUser => _owner != null && AuthService.currentUser?.id == _owner;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ProfileNotifier.revision.addListener(_refresh);
    KantinProfileService.revision.addListener(_refresh);
    MenuService.revision.addListener(_refresh);
    _auth = AuthService.authStateChanges.listen((_) {
      if (mounted && !_sameUser) {
        _request++;
        setState(() {
          _data = null;
          _loading = false;
          _error = 'Sesi pengguna berubah.';
        });
      }
    }, onError: (Object _) {});
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      final state = WidgetsBinding.instance.lifecycleState;
      if (mounted &&
          (state == null || state == AppLifecycleState.resumed) &&
          ModalRoute.of(context)?.isCurrent == true &&
          !_loading &&
          !_saving) {
        unawaited(_load());
      }
    });
    unawaited(_load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _auth?.cancel();
    ProfileNotifier.revision.removeListener(_refresh);
    KantinProfileService.revision.removeListener(_refresh);
    MenuService.revision.removeListener(_refresh);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refresh();
    }
  }

  void _refresh() {
    if (mounted && !_saving) {
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    if (!mounted || !_sameUser) {
      return;
    }
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await KantinSellerService.getDashboard(_owner!);
      if (!mounted || !_sameUser || request != _request) {
        return;
      }
      setState(() => _data = data);
    } catch (_) {
      if (!mounted || request != _request) {
        return;
      }
      setState(() {
        _data = null;
        _error =
            'Gagal memuat dashboard kantin. Periksa koneksi dan hak akses.';
      });
    } finally {
      if (mounted && request == _request) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _open(String route) async {
    if (!_sameUser || _saving) {
      return;
    }
    await Navigator.pushNamed(context, route);
    if (mounted && _sameUser) {
      await _load();
    }
  }

  void _home() {
    Navigator.pushNamedAndRemoveUntil(context, AppRoutes.home, (_) => false);
  }

  Future<void> _toggle(KantinModel kantin, bool value) async {
    if (_saving || _loading || !_sameUser || !kantin.isApproved) {
      return;
    }
    setState(() => _saving = true);
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(value ? 'Buka kantin?' : 'Tutup kantin?'),
          content: Text(
            value
                ? 'Kantin dapat menerima pesanan baru sesuai aturan pemesanan dan jam pengambilan.'
                : 'Pesanan baru tidak diterima. Pesanan yang sudah masuk tetap harus diselesaikan.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(value ? 'Buka' : 'Tutup'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted || !_sameUser) {
        return;
      }
      await KantinSellerService.setOpen(
        ownerId: _owner!,
        kantinId: kantin.id,
        isOpen: value,
      );
      if (!mounted || !_sameUser) {
        return;
      }
      await _load();
      if (mounted && _sameUser) {
        final matches =
            _data?.kantin?.id == kantin.id &&
            _data?.kantin?.isApproved == true &&
            _data?.kantin?.isOpen == value;
        _message(
          matches
              ? (value ? 'Kantin berhasil dibuka.' : 'Kantin berhasil ditutup.')
              : 'Perubahan dikirim. Periksa kembali status kantin terbaru.',
        );
      }
    } catch (_) {
      if (mounted && _sameUser) {
        await _load();
        if (mounted && _sameUser) {
          _message(
            'Status belum dapat dipastikan. Periksa data terbaru dan coba lagi.',
          );
        }
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  void _message(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final data = _sameUser ? _data : null;
    final kantin = data?.kantin;
    return Scaffold(
      appBar: AppHeader(
        title: const Text('Dashboard Kantin'),
        actions: [NotificationBell(onReturn: _load, orderOnly: true)],
      ),
      drawer: const AppDrawer(),
      bottomNavigationBar: data?.profile.isPenjual == true && kantin != null
          ? const KantinBottomNav(currentIndex: 0)
          : null,
      body: AppBackground(
        variant: AppBackgroundVariant.abstractOverlay,
        overlayOpacity: 0.10,
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: data == null
                    ? (_loading && _sameUser
                          ? const AppLoading(
                              message: 'Memuat dashboard kantin...',
                            )
                          : Center(
                              child: SingleChildScrollView(
                                child: AppErrorState(
                                  message:
                                      _error ??
                                      'Sesi atau data kantin tidak tersedia.',
                                  onRetry: _sameUser ? _load : null,
                                ),
                              ),
                            ))
                    : RefreshIndicator(
                        onRefresh: () async {
                          if (!_saving) {
                            await _load();
                          }
                        },
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(AppSpacing.pagePadding),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 860),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _greeting(data.profile),
                                  const SizedBox(height: 16),
                                  if (_loading || _saving) ...[
                                    const LinearProgressIndicator(),
                                    const SizedBox(height: 12),
                                  ],
                                  if (kantin == null)
                                    _unavailable(data.profile)
                                  else ...[
                                    _kantinCard(kantin),
                                    const SizedBox(height: 16),
                                    _operationalCard(kantin),
                                    const SizedBox(height: 20),
                                    Text(
                                      'Ringkasan Kantin',
                                      style: AppTypography.sectionTitle,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Data sepanjang waktu dari kantin milikmu.',
                                      style: AppTypography.description,
                                    ),
                                    const SizedBox(height: 12),
                                    _statistics(data.stats),
                                    const SizedBox(height: 24),
                                    Text(
                                      'Kelola Kantinmu',
                                      style: AppTypography.sectionTitle,
                                    ),
                                    const SizedBox(height: 12),
                                    _shortcut(
                                      Icons.restaurant_menu_outlined,
                                      'Kelola Menu',
                                      kantin.isApproved
                                          ? 'Tambah, edit, dan atur ketersediaan menu'
                                          : 'Lihat menu (mode baca saja)',
                                      AppRoutes.kantinMenu,
                                      enabled: true,
                                    ),
                                    const SizedBox(height: 10),
                                    _shortcut(
                                      Icons.receipt_long_outlined,
                                      'Pesanan Masuk',
                                      'Terima dan kelola pesanan pembeli',
                                      AppRoutes.kantinPesanan,
                                      enabled: true,
                                    ),
                                    const SizedBox(height: 10),
                                    _shortcut(
                                      Icons.storefront_outlined,
                                      'Profil Kantin',
                                      'Lihat dan kelola informasi kantin',
                                      AppRoutes.kantinProfil,
                                      enabled: true,
                                    ),
                                    const SizedBox(height: 12),
                                    OutlinedButton(
                                      onPressed: _saving
                                          ? null
                                          : () =>
                                                _open(AppRoutes.kantinMenunggu),
                                      child: const Text('Lihat Status Kantin'),
                                    ),
                                    const SizedBox(height: 24),
                                    Text(
                                      'Layanan Administrasi',
                                      style: AppTypography.sectionTitle,
                                    ),
                                    const SizedBox(height: 12),
                                    _shortcut(
                                      Icons.assignment_outlined,
                                      'Permintaan Perubahan Status',
                                      'Ajukan dan pantau permintaan kepada admin',
                                      AppRoutes.kantinStatusRequests,
                                      enabled: true,
                                    ),
                                    const SizedBox(height: 10),
                                    _shortcut(
                                      Icons.history_rounded,
                                      'Riwayat Kantin',
                                      'Lihat kantin yang pernah kamu kelola',
                                      AppRoutes.kantinHistory,
                                      enabled: true,
                                    ),
                                    const SizedBox(height: 20),
                                    CustomerServiceBanner(
                                      message:
                                          'Halo, Customer Service Pojok Kantin!\n\n'
                                          'Saya ingin meminta bantuan terkait kantin saya di kantin belakang Unsika.\n\n'
                                          'Nama pemilik: ${data.profile.displayName}\n'
                                          'Nama kantin: ${kantin.nama}\n'
                                          'Lokasi: ${kantin.lokasi}\n\n'
                                          'Keperluan: ',
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
              ),
              if (data?.profile.isPenjual == true && kantin != null)
                const SellerActivityPanel(),
            ],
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
              'Panel Penjual',
              style: AppTypography.caption.copyWith(
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Halo, ${profile.displayName}!',
              style: AppTypography.pageTitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Text(
              'Semangat berjualan hari ini!',
              style: AppTypography.description,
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
          onTap: _saving ? null : () => _open(AppRoutes.profil),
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

  Widget _unavailable(UserProfile profile) => AppDecoratedCard(
    showBorder: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(Icons.info_outline, size: 44, color: AppTheme.primary),
        const SizedBox(height: 12),
        Text(
          profile.isPenjual ? 'Kantin Belum Tersedia' : 'Akses Penjual Berubah',
          style: AppTypography.sectionTitle,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        const Text(
          'Muat ulang data atau kembali ke Beranda untuk memperbarui akses akun.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),
        FilledButton(onPressed: _home, child: const Text('Kembali ke Beranda')),
      ],
    ),
  );

  Widget _kantinCard(KantinModel k) => AppDecoratedCard(
    showBorder: true,
    padding: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 16 / 9,
          child: AppNetworkImage(path: k.imageUrl, type: AppImageType.kantin),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(k.nama, style: AppTypography.pageTitle),
              const SizedBox(height: 8),
              Text(
                k.status.label,
                style: AppTypography.caption.copyWith(
                  color: k.isApproved ? AppTheme.success : AppTheme.error,
                ),
              ),
              const SizedBox(height: 12),
              _info(Icons.location_on_outlined, k.lokasi),
              const SizedBox(height: 8),
              _info(Icons.schedule_rounded, '${k.jamOperasional} WIB'),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _info(IconData icon, String value) => Row(
    children: [
      Icon(icon, color: AppTheme.primary, size: 20),
      const SizedBox(width: 8),
      Expanded(child: Text(value, style: AppTypography.body)),
    ],
  );

  Widget _operationalCard(KantinModel k) {
    final suspended = k.status == KantinRegistrationStatus.suspended;
    return AppDecoratedCard(
      variant: AppCardVariant.maroon,
      showAbstract: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Status Operasional',
            style: AppTypography.sectionTitle.copyWith(color: Colors.white),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  suspended ? 'Dinonaktifkan sementara' : k.operationalLabel,
                  style: AppTypography.cardTitle.copyWith(color: Colors.white),
                ),
              ),
              Switch(
                value: k.isOperationallyOpen,
                onChanged: _loading || _saving || !k.isApproved
                    ? null
                    : (value) => _toggle(k, value),
                activeColor: Colors.white,
                activeTrackColor: AppTheme.success,
                inactiveThumbColor: Colors.white,
                inactiveTrackColor: const Color(0xFFAF7B85),
                trackOutlineColor: const WidgetStatePropertyAll(
                  Colors.transparent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            suspended
                ? 'Admin menonaktifkan kantin. Pesanan lama tetap perlu diselesaikan.'
                : k.isOperationallyOpen
                ? 'Menerima pesanan sesuai aturan pemesanan dan jam pengambilan.'
                : 'Tidak menerima pesanan baru. Pesanan sebelumnya tetap harus diselesaikan.',
            style: AppTypography.description.copyWith(color: Colors.white),
          ),
          if (suspended && k.alasanSuspend?.trim().isNotEmpty == true) ...[
            const SizedBox(height: 10),
            Text(
              'Alasan: ${k.alasanSuspend}',
              style: AppTypography.body.copyWith(color: Colors.white),
            ),
          ],
        ],
      ),
    );
  }

  Widget _statistics(SellerDashboardStats? stats) {
    if (stats == null) {
      return const AppDecoratedCard(
        showBorder: true,
        child: Text(
          'Statistik belum tersedia. Tarik halaman ke bawah untuk memuat ulang.',
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 720
            ? 4
            : constraints.maxWidth >= 280
            ? 2
            : 1;
        final width = (constraints.maxWidth - (columns - 1) * 12) / columns;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            SizedBox(
              width: width,
              child: _stat(
                'Total Menu',
                stats.menuCount,
                Icons.restaurant_menu,
                AppCardVariant.sage,
              ),
            ),
            SizedBox(
              width: width,
              child: _stat(
                'Pesanan Baru',
                stats.pendingOrders,
                Icons.receipt_long,
                AppCardVariant.peach,
              ),
            ),
            SizedBox(
              width: width,
              child: _stat(
                'Pesanan Aktif',
                stats.activeOrders,
                Icons.pending_actions,
                AppCardVariant.lavender,
              ),
            ),
            SizedBox(
              width: width,
              child: _stat(
                'Selesai & Lunas',
                stats.completedOrders,
                Icons.task_alt,
                AppCardVariant.cream,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _stat(
    String title,
    int count,
    IconData icon,
    AppCardVariant variant,
  ) => AppDecoratedCard(
    variant: variant,
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: AppTheme.primary),
        const SizedBox(height: 8),
        Text(
          '$count',
          style: AppTypography.statistic.copyWith(color: AppTheme.primary),
        ),
        const SizedBox(height: 4),
        Text(title, style: AppTypography.caption),
      ],
    ),
  );

  Widget _shortcut(
    IconData icon,
    String title,
    String subtitle,
    String route, {
    required bool enabled,
  }) => AppDecoratedCard(
    showBorder: true,
    padding: const EdgeInsets.all(14),
    onTap: enabled && !_saving ? () => _open(route) : null,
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
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: AppTypography.caption.copyWith(
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
        Icon(
          enabled ? Icons.chevron_right_rounded : Icons.lock_outline,
          color: AppTheme.textSecondary,
          size: 20,
        ),
      ],
    ),
  );
}
