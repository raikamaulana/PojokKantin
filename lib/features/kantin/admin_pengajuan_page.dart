import 'package:flutter/material.dart';

import '../../core/app_typography.dart';
import '../../core/models/image_config.dart';
import '../../core/models/kantin_model.dart';
import '../../core/route_names.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/kantin_review_service.dart';
import '../../core/theme.dart';
import '../../shared/app_background.dart';
import '../../shared/app_decorated_card.dart';
import '../../shared/app_drawer.dart';
import '../../shared/app_empty_state.dart';
import '../../shared/app_error_state.dart';
import '../../shared/app_header.dart';
import '../../shared/app_loading.dart';
import '../../shared/app_network_image.dart';

class AdminPengajuanPage extends StatefulWidget {
  const AdminPengajuanPage({super.key});

  @override
  State<AdminPengajuanPage> createState() => _AdminPengajuanPageState();
}

class _AdminPengajuanPageState extends State<AdminPengajuanPage> {
  final _owner = AuthService.currentUser?.id;
  List<KantinModel>? _items;
  bool _loading = false;
  String? _error;
  bool get _sameUser => _owner != null && AuthService.currentUser?.id == _owner;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_loading || !_sameUser) {
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await KantinReviewService.getPending(_owner!);
      if (!mounted || !_sameUser) {
        return;
      }
      setState(() => _items = rows);
    } catch (_) {
      if (mounted && _sameUser) {
        setState(() {
          _items = null;
          _error = 'Gagal memuat pengajuan. Periksa koneksi dan hak akses.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _open(String id) async {
    await Navigator.pushNamed(
      context,
      AppRoutes.adminPengajuanDetail,
      arguments: id,
    );
    if (mounted) {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      appBar: AppHeader(
        title: const Text('Pengajuan Kantin'),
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
          child: !_sameUser
              ? const Center(child: Text('Sesi pengguna berubah.'))
              : items == null
              ? (_loading
                    ? const AppLoading()
                    : SingleChildScrollView(
                        child: AppErrorState(
                          message: _error ?? 'Data belum tersedia.',
                          onRetry: _load,
                        ),
                      ))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(20),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 860),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              '${items.length} pengajuan menunggu',
                              style: AppTypography.sectionTitle,
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Periksa informasi pemohon dan kantin sebelum memberi keputusan.',
                              style: AppTypography.description,
                            ),
                            const SizedBox(height: 16),
                            if (_loading) const LinearProgressIndicator(),
                            if (items.isEmpty)
                              const AppEmptyState(
                                icon: Icons.fact_check_outlined,
                                title: 'Belum Ada Pengajuan',
                                description:
                                    'Pengajuan baru akan muncul di sini.',
                              ),
                            for (final item in items) ...[
                              _card(item),
                              const SizedBox(height: 12),
                            ],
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

  Widget _card(KantinModel item) => AppDecoratedCard(
    showBorder: true,
    padding: const EdgeInsets.all(14),
    onTap: _loading ? null : () => _open(item.id),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: AppNetworkImage(
            path: item.imageUrl,
            type: AppImageType.kantin,
            width: 76,
            height: 76,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(item.nama, style: AppTypography.cardTitle),
              const SizedBox(height: 4),
              Text(item.lokasi, style: AppTypography.caption),
              Text('${item.jamOperasional} WIB', style: AppTypography.caption),
              const SizedBox(height: 6),
              Text(
                item.status.label,
                style: AppTypography.caption.copyWith(
                  color: const Color(0xFF835022),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Lihat detail pemohon',
                style: AppTypography.caption.copyWith(color: AppTheme.primary),
              ),
            ],
          ),
        ),
        const Icon(Icons.chevron_right_rounded, color: AppTheme.primary),
      ],
    ),
  );
}
