import 'dart:async';

import 'package:flutter/material.dart';
import '../../core/app_typography.dart';
import '../../core/models/image_config.dart';
import '../../core/models/kantin_model.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/kantin_service.dart';
import '../../core/theme.dart';
import '../../shared/app_background.dart';
import '../../shared/app_decorated_card.dart';
import '../../shared/app_empty_state.dart';
import '../../shared/app_error_state.dart';
import '../../shared/app_header.dart';
import '../../shared/app_loading.dart';
import '../../shared/app_network_image.dart';
import '../../shared/kantin_owner_badge.dart';

// Katalog kantin nyata. Daftar menu dan pemesanan diintegrasikan pada fase berikutnya.
class KantinMenuListPage extends StatefulWidget {
  final String? kantinId;
  const KantinMenuListPage({super.key, this.kantinId});
  @override
  State<KantinMenuListPage> createState() => _KantinMenuListPageState();
}

class _KantinMenuListPageState extends State<KantinMenuListPage>
    with WidgetsBindingObserver {
  final _owner = AuthService.currentUser?.id;
  List<KantinModel> _rows = [];
  String? _selectedId;
  String? _error;
  bool _loading = true;
  final _search = TextEditingController();
  int _request = 0;
  Timer? _timer;
  bool get _same => _owner != null && AuthService.currentUser?.id == _owner;
  @override
  void initState() {
    super.initState();
    _selectedId = widget.kantinId;
    WidgetsBinding.instance.addObserver(this);
    _load();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      final state = WidgetsBinding.instance.lifecycleState;
      if (mounted &&
          !_loading &&
          ModalRoute.of(context)?.isCurrent == true &&
          (state == null || state == AppLifecycleState.resumed)) {
        _load();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _search.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _load();
    }
  }

  Future<void> _load() async {
    if (!mounted || !_same) {
      return;
    }
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await KantinService.getApprovedKantins();
      if (!mounted || !_same || request != _request) {
        return;
      }
      setState(() => _rows = rows);
    } catch (_) {
      if (mounted && request == _request) {
        setState(() {
          _rows = [];
          _error = 'Gagal memuat daftar kantin.';
        });
      }
    } finally {
      if (mounted && request == _request) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final matches = _rows.where((k) => k.id == _selectedId);
    final selected = matches.isEmpty ? null : matches.first;
    final query = _search.text.toLowerCase().trim();
    final rows = _rows
        .where(
          (k) => '${k.nama} ${k.lokasi} ${k.deskripsi}'.toLowerCase().contains(
            query,
          ),
        )
        .toList();
    return Scaffold(
      appBar: AppHeader(
        title: Text(_selectedId == null ? 'Daftar Kantin' : 'Detail Kantin'),
        actions: [
          IconButton(
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
            tooltip: 'Muat ulang',
          ),
        ],
      ),
      body: AppBackground(
        variant: AppBackgroundVariant.abstractOverlay,
        overlayOpacity: .10,
        child: SafeArea(
          child: !_same
              ? const Center(child: Text('Sesi berubah.'))
              : _loading
              ? const AppLoading()
              : _error != null
              ? Center(
                  child: AppErrorState(message: _error!, onRetry: _load),
                )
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
                            if (_selectedId != null) ...[
                              OutlinedButton.icon(
                                onPressed: () =>
                                    setState(() => _selectedId = null),
                                icon: const Icon(Icons.storefront_outlined),
                                label: const Text('Lihat Semua Kantin'),
                              ),
                              const SizedBox(height: 16),
                              if (selected == null)
                                const AppEmptyState(
                                  icon: Icons.storefront_outlined,
                                  title: 'Kantin Tidak Tersedia',
                                  description:
                                      'Kantin ini tidak lagi tercantum dalam daftar kantin terdaftar.',
                                )
                              else ...[
                                _card(selected, detail: true),
                                const SizedBox(height: 20),
                                Text(
                                  'Menu Kantin',
                                  style: AppTypography.sectionTitle,
                                ),
                                const SizedBox(height: 8),
                                const AppDecoratedCard(
                                  showBorder: true,
                                  child: Text(
                                    'Katalog menu sedang disiapkan. Pemesanan belum tersedia.',
                                  ),
                                ),
                              ],
                            ] else ...[
                              TextField(
                                controller: _search,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(
                                  prefixIcon: Icon(Icons.search),
                                  hintText: 'Cari nama atau lokasi kantin',
                                ),
                              ),
                              const SizedBox(height: 16),
                              if (rows.isEmpty)
                                const AppEmptyState(
                                  icon: Icons.storefront_outlined,
                                  title: 'Kantin Tidak Ditemukan',
                                  description: 'Belum ada kantin yang sesuai.',
                                ),
                              for (final k in rows) ...[
                                _card(k),
                                const SizedBox(height: 12),
                              ],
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

  Widget _card(KantinModel k, {bool detail = false}) => AppDecoratedCard(
    showBorder: true,
    onTap: detail ? null : () => setState(() => _selectedId = k.id),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: AppNetworkImage(path: k.imageUrl, type: AppImageType.kantin),
          ),
        ),
        const SizedBox(height: 12),
        Text(k.nama, style: AppTypography.sectionTitle),
        Text(
          k.operationalLabel,
          style: AppTypography.body.copyWith(
            color: k.isOperationallyOpen ? AppTheme.success : AppTheme.error,
          ),
        ),
        const SizedBox(height: 6),
        Text(k.lokasi),
        Text('${k.jamOperasional} WIB'),
        if (k.ownerId == _owner) ...[
          const SizedBox(height: 8),
          const KantinOwnerBadge(),
        ],
        if (detail) ...[const SizedBox(height: 12), Text(k.deskripsi)],
        if (!detail)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'Lihat detail',
              style: TextStyle(color: AppTheme.primary),
            ),
          ),
      ],
    ),
  );
}
