import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/app_gradients.dart';
import '../../core/app_typography.dart';
import '../../core/models/catalog_menu.dart';
import '../../core/models/image_config.dart';
import '../../core/models/menu_model.dart';
import '../../core/route_names.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/menu_catalog_service.dart';
import '../../core/theme.dart';
import '../../shared/app_decorated_card.dart';
import '../../shared/app_empty_state.dart';
import '../../shared/app_error_state.dart';
import '../../shared/app_header.dart';
import '../../shared/app_loading.dart';
import '../../shared/app_network_image.dart';
import 'catalog_background.dart';

class MenuDetailPage extends StatefulWidget {
  const MenuDetailPage({super.key, required this.menuId});
  final String menuId;

  @override
  State<MenuDetailPage> createState() => _MenuDetailPageState();
}

class _MenuDetailPageState extends State<MenuDetailPage>
    with WidgetsBindingObserver {
  final _owner = AuthService.currentUser?.id;
  CatalogMenu? _item;
  String? _error;
  bool _loading = true;
  int _request = 0;
  Timer? _timer;
  StreamSubscription<dynamic>? _auth;

  bool get _same => _owner != null && AuthService.currentUser?.id == _owner;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _auth = AuthService.authStateChanges.listen((_) {
      if (mounted && !_same) {
        _request++;
        setState(() {
          _item = null;
          _loading = false;
        });
      }
    }, onError: (Object _) {});
    unawaited(_load());
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      final state = WidgetsBinding.instance.lifecycleState;
      if (mounted &&
          !_loading &&
          ModalRoute.of(context)?.isCurrent == true &&
          (state == null || state == AppLifecycleState.resumed)) {
        unawaited(_load(quiet: true));
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _auth?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        mounted &&
        ModalRoute.of(context)?.isCurrent == true) {
      unawaited(_load(quiet: true));
    }
  }

  Future<void> _load({bool quiet = false}) async {
    if (!mounted || !_same) {
      return;
    }
    final request = ++_request;
    if (!quiet) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final item = await MenuCatalogService.getDetail(widget.menuId);
      if (!mounted || !_same || request != _request) {
        return;
      }
      setState(() {
        _item = item;
        _error = null;
      });
    } catch (_) {
      if (mounted && _same && request == _request) {
        setState(() {
          _item = null;
          _error = 'Gagal memuat detail menu.';
        });
      }
    } finally {
      if (mounted && request == _request) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _openKantin(String id) async {
    await Navigator.pushNamed(context, AppRoutes.kantinMenuList, arguments: id);
    if (mounted && _same) {
      await _load(quiet: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = _same && !_loading && _error == null ? _item : null;
    return Scaffold(
      appBar: AppHeader(
        title: const Text('Detail Menu'),
        actions: [
          IconButton(
            onPressed: _loading ? null : () => _load(),
            tooltip: 'Muat ulang',
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: CatalogBackground(child: _content(item)),
      bottomNavigationBar: item == null
          ? null
          : SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: AppTheme.divider)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const ElevatedButton(
                      onPressed: null,
                      child: Text('Tambah ke Keranjang'),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      !item.menu.tersedia
                          ? 'Menu sedang tidak tersedia.'
                          : !item.kantin.isOperationallyOpen
                          ? 'Kantin sedang tutup.'
                          : 'Pemesanan belum tersedia.',
                      textAlign: TextAlign.center,
                      style: AppTypography.description,
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _content(CatalogMenu? item) {
    if (!_same) {
      return const Center(child: Text('Sesi berubah.'));
    }
    if (_loading) {
      return const AppLoading(message: 'Memuat detail menu...');
    }
    if (_error != null) {
      return AppErrorState(message: _error!, onRetry: () => _load());
    }
    if (item == null) {
      return AppEmptyState(
        icon: Icons.restaurant_menu_outlined,
        title: 'Menu Tidak Ditemukan',
        description:
            'Menu mungkin sudah dihapus atau kantinnya tidak lagi aktif.',
        actionLabel: 'Kembali',
        onAction: () => Navigator.maybePop(context),
      );
    }
    final menu = item.menu;
    final kantin = item.kantin;
    return RefreshIndicator(
      onRefresh: () => _load(quiet: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: AppNetworkImage(
                    path: menu.imageUrl,
                    type: AppImageType.menu,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          AppDecoratedCard(
            showBorder: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _badge(
                      menu.kategori.label,
                      AppTheme.tint,
                      AppTheme.primary,
                    ),
                    _badge(
                      item.availabilityLabel,
                      item.canOrder ? AppTheme.sage : AppTheme.softBlush,
                      item.canOrder ? AppTheme.success : AppTheme.error,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(menu.nama, style: AppTypography.pageTitle),
                const SizedBox(height: 10),
                Text(
                  MenuModel.rupiah(menu.harga),
                  style: AppTypography.price.copyWith(
                    color: AppTheme.accent,
                    fontSize: 24,
                  ),
                ),
                if (menu.deskripsi.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Divider(),
                  const SizedBox(height: 12),
                  const Text('Deskripsi Menu', style: AppTypography.cardTitle),
                  const SizedBox(height: 8),
                  Text(menu.deskripsi, style: AppTypography.body),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Text('Informasi Kantin', style: AppTypography.sectionTitle),
          const SizedBox(height: 10),
          AppDecoratedCard(
            variant: AppCardVariant.blush,
            onTap: () => _openKantin(kantin.id),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: AppNetworkImage(
                    path: kantin.imageUrl,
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
                      Text(kantin.nama, style: AppTypography.cardTitle),
                      const SizedBox(height: 4),
                      Text(kantin.lokasi, style: AppTypography.caption),
                      const SizedBox(height: 4),
                      Text(
                        '${kantin.jamOperasional} WIB',
                        style: AppTypography.caption,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        kantin.operationalLabel,
                        style: AppTypography.caption.copyWith(
                          color: kantin.isOperationallyOpen
                              ? AppTheme.success
                              : AppTheme.error,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppTheme.primary,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _badge(String label, Color background, Color foreground) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: AppTypography.caption.copyWith(color: foreground),
    ),
  );
}
