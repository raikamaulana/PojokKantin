import 'package:flutter/material.dart';

import '../../core/app_typography.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/models/image_config.dart';
import '../../core/models/kantin_location.dart';
import '../../core/models/kantin_model.dart';
import '../../core/models/kantin_registration_status.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/kantin_service.dart';
import '../../core/theme.dart';
import '../../shared/app_background.dart';
import '../../shared/app_decorated_card.dart';
import '../../shared/app_drawer.dart';
import '../../shared/app_empty_state.dart';
import '../../shared/app_error_state.dart';
import '../../shared/app_header.dart';
import '../../shared/app_loading.dart';
import '../../shared/app_network_image.dart';

// Daftar read-only sementara. Aksi CRUD dan review ditambahkan di fase terkait.
enum AdminOverviewType { pengajuan, kantin, lokasi }

class AdminKantinOverviewPage extends StatefulWidget {
  final AdminOverviewType type;
  const AdminKantinOverviewPage({super.key, required this.type});

  @override
  State<AdminKantinOverviewPage> createState() =>
      _AdminKantinOverviewPageState();
}

class _AdminKantinOverviewPageState extends State<AdminKantinOverviewPage> {
  List<KantinModel> _kantins = [];
  List<KantinZone> _zones = [];
  List<KantinSlot> _slots = [];
  bool _loading = true;
  bool _loaded = false;
  String? _error;
  int _requestId = 0;
  String? _loadedUser;

  bool get _isLocation => widget.type == AdminOverviewType.lokasi;
  bool get _isPending => widget.type == AdminOverviewType.pengajuan;
  String get _title => switch (widget.type) {
    AdminOverviewType.pengajuan => 'Pengajuan Kantin',
    AdminOverviewType.kantin => 'Daftar Kantin',
    AdminOverviewType.lokasi => 'Kelola Lokasi Kantin',
  };
  String get _notice => switch (widget.type) {
    AdminOverviewType.pengajuan =>
      'Daftar pengajuan asli. Persetujuan dan penolakan tersedia pada Fase 6.5.',
    AdminOverviewType.kantin =>
      'Daftar kantin terdaftar. Pengelolaan status tersedia pada Fase 6.8.',
    AdminOverviewType.lokasi =>
      'Daftar zona dan slot asli. Tambah dan ubah lokasi tersedia pada Fase 6.3.',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final requestId = ++_requestId;
    final userId = AuthService.currentUser?.id;
    setState(() {
      _loading = true;
      _error = null;
      if (_loadedUser != userId) {
        _loaded = false;
        _kantins = [];
        _zones = [];
        _slots = [];
      }
    });
    try {
      final profile = await AuthService.getCurrentProfile();
      if (!mounted || requestId != _requestId) return;
      if (userId == null ||
          profile['id'] != userId ||
          profile['role'] != 'admin' ||
          AuthService.currentUser?.id != userId) {
        throw StateError('Akses admin tidak tersedia.');
      }
      final List<KantinModel> kantins;
      final List<KantinZone> zones;
      final List<KantinSlot> slots;
      if (_isLocation) {
        zones = await KantinService.getZones();
        slots = await KantinService.getSlots();
        kantins = [];
      } else {
        final all = await KantinService.getAdminKantins();
        kantins = all
            .where(
              (k) => _isPending
                  ? k.status == KantinRegistrationStatus.pending
                  : (k.isApproved ||
                        k.status == KantinRegistrationStatus.suspended),
            )
            .toList();
        zones = [];
        slots = [];
      }
      if (!mounted || requestId != _requestId) return;
      if (AuthService.currentUser?.id != userId) {
        throw StateError('Session pengguna berubah.');
      }
      setState(() {
        _kantins = kantins;
        _zones = zones;
        _slots = slots;
        _loaded = true;
        _loadedUser = userId;
      });
    } catch (error) {
      if (!mounted || requestId != _requestId) return;
      debugPrint('[AdminOverview] ${error.runtimeType}');
      setState(() {
        _loaded = false;
        _kantins = [];
        _zones = [];
        _slots = [];
        _error = 'Gagal memuat data. Periksa koneksi dan hak akses akun.';
      });
    } finally {
      if (mounted && requestId == _requestId) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppHeader(
      title: Text(_title),
      actions: [
        IconButton(
          tooltip: 'Muat ulang',
          onPressed: _loading ? null : _load,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    drawer: const AppDrawer(),
    body: AppBackground(
      variant: AppBackgroundVariant.abstractOverlay,
      overlayOpacity: 0.10,
      child: SafeArea(
        child: !_loaded
            ? (_loading
                  ? const AppLoading()
                  : Center(
                      child: SingleChildScrollView(
                        child: AppErrorState(
                          message: _error ?? 'Data belum tersedia.',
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
                      constraints: const BoxConstraints(maxWidth: 860),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AppDecoratedCard(
                            showBorder: true,
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.info_outline,
                                  color: AppTheme.primary,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _notice,
                                    style: AppTypography.description,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          if (_loading) const LinearProgressIndicator(),
                          if (_isLocation)
                            ..._locationCards()
                          else
                            ..._kantinCards(),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
      ),
    ),
  );

  List<Widget> _kantinCards() {
    if (_kantins.isEmpty) {
      return [
        AppEmptyState(
          icon: Icons.storefront_outlined,
          title: _isPending
              ? 'Belum Ada Pengajuan'
              : 'Belum Ada Kantin Terdaftar',
          description: _isPending
              ? 'Pengajuan baru akan muncul di sini.'
              : 'Kantin yang disetujui akan muncul di sini.',
        ),
      ];
    }
    return [
      Text(
        '${_kantins.length} ${_isPending ? 'pengajuan menunggu' : 'kantin terdaftar'}',
        style: AppTypography.sectionTitle,
      ),
      const SizedBox(height: 12),
      for (final k in _kantins) ...[
        AppDecoratedCard(
          showBorder: true,
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: AppNetworkImage(
                  path: k.imageUrl,
                  type: AppImageType.kantin,
                  width: 80,
                  height: 80,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(k.nama, style: AppTypography.cardTitle),
                    const SizedBox(height: 4),
                    Text(
                      k.lokasi,
                      style: AppTypography.caption.copyWith(
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    Text(
                      '${k.jamOperasional} WIB',
                      style: AppTypography.caption.copyWith(
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    _tag(
                      k.status.label,
                      k.isApproved ? AppTheme.success : AppTheme.primary,
                    ),
                    if (k.isApproved) ...[
                      const SizedBox(height: 4),
                      Text(
                        k.operationalLabel,
                        style: AppTypography.caption.copyWith(
                          color: k.isOperationallyOpen
                              ? AppTheme.success
                              : AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
    ];
  }

  List<Widget> _locationCards() {
    if (_zones.isEmpty) {
      return [
        const AppEmptyState(
          icon: Icons.map_outlined,
          title: 'Belum Ada Zona',
          description: 'Zona lokasi kantin akan ditampilkan di sini.',
        ),
      ];
    }
    return [
      Text(
        '${_zones.length} zona • ${_slots.length} slot',
        style: AppTypography.sectionTitle,
      ),
      const SizedBox(height: 12),
      for (final zone in _zones) ...[
        AppDecoratedCard(
          showBorder: true,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(zone.nama, style: AppTypography.cardTitle),
                  ),
                  _tag(
                    zone.isActive ? 'Aktif' : 'Nonaktif',
                    zone.isActive ? AppTheme.success : AppTheme.textSecondary,
                  ),
                ],
              ),
              if (zone.deskripsi?.trim().isNotEmpty == true) ...[
                const SizedBox(height: 4),
                Text(zone.deskripsi!, style: AppTypography.description),
              ],
              const SizedBox(height: 12),
              if (!_slots.any((s) => s.zoneId == zone.id))
                const Text('Belum ada slot.', style: AppTypography.description)
              else
                for (final slot
                    in (_slots.where((s) => s.zoneId == zone.id).toList()
                      ..sort((a, b) => a.nomor.compareTo(b.nomor)))) ...[
                  const Divider(),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 20,
                        color: AppTheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Slot No. ${slot.nomor}',
                              style: AppTypography.cardTitle,
                            ),
                            if (slot.namaKantin != null)
                              Text(
                                slot.namaKantin!,
                                style: AppTypography.caption,
                              ),
                            Text(
                              slot.status.label,
                              style: AppTypography.caption.copyWith(
                                color: _slotColor(slot.status),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
    ];
  }

  Color _slotColor(KantinSlotStatus status) => switch (status) {
    KantinSlotStatus.tersedia => AppTheme.success,
    KantinSlotStatus.nonaktif => AppTheme.textSecondary,
    KantinSlotStatus.pengajuan => const Color(0xFF835022),
    KantinSlotStatus.terisi => AppTheme.primary,
    KantinSlotStatus.suspended => const Color(0xFF835022),
  };

  Widget _tag(String label, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(label, style: AppTypography.caption.copyWith(color: color)),
  );
}
