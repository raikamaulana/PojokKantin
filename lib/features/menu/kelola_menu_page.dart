import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/app_gradients.dart';
import '../../core/app_typography.dart';
import '../../core/models/image_config.dart';
import '../../core/models/menu_model.dart';
import '../../core/route_names.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/menu_service.dart';
import '../../core/theme.dart';
import '../../shared/app_decorated_card.dart';
import '../../shared/app_drawer.dart';
import '../../shared/app_error_state.dart';
import '../../shared/app_header.dart';
import '../../shared/app_loading.dart';
import '../../shared/app_network_image.dart';
import '../../shared/kantin_bottom_nav.dart';
import 'seller_menu_background.dart';

class KelolaMenuPage extends StatefulWidget {
  const KelolaMenuPage({super.key});

  @override
  State<KelolaMenuPage> createState() => _KelolaMenuPageState();
}

class _KelolaMenuPageState extends State<KelolaMenuPage>
    with WidgetsBindingObserver {
  final _owner = AuthService.currentUser?.id;
  final _search = TextEditingController();
  StreamSubscription<dynamic>? _auth;
  SellerMenus? _data;
  MenuCategory? _category;
  bool _loading = true, _busy = false;
  String? _error;
  int _request = 0;

  bool get _sameUser => _owner != null && AuthService.currentUser?.id == _owner;
  bool get _editable =>
      _sameUser && !_busy && !_loading && _data?.kantin?.isApproved == true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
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
    unawaited(_load());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _auth?.cancel();
    _search.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        !_busy &&
        mounted &&
        ModalRoute.of(context)?.isCurrent == true) {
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
      final data = await MenuService.getSellerMenus(_owner!);
      if (!mounted || !_sameUser || request != _request) {
        return;
      }
      setState(() => _data = data);
    } catch (_) {
      if (mounted && _sameUser && request == _request) {
        setState(() {
          _data = null;
          _error = 'Menu gagal dimuat. Periksa koneksi dan coba lagi.';
        });
      }
    } finally {
      if (mounted && request == _request) {
        setState(() => _loading = false);
      }
    }
  }

  void _message(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _open(MenuModel? menu) async {
    if (!_editable) {
      return;
    }
    FocusScope.of(context).unfocus();
    await Navigator.pushNamed(
      context,
      menu == null ? AppRoutes.kantinMenuTambah : AppRoutes.kantinMenuEdit,
      arguments: menu?.id,
    );
    if (mounted && _sameUser) {
      await _load();
    }
  }

  Future<void> _mutate(MenuModel menu, {bool? available}) async {
    if (!_editable) {
      return;
    }
    setState(() => _busy = true);
    try {
      if (available == null) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Hapus menu?'),
            content: Text(
              'Menu "${menu.nama}" akan disembunyikan dari daftar menu. '
              'Riwayat pesanan tetap tersimpan.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Batal'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: TextButton.styleFrom(foregroundColor: AppTheme.error),
                child: const Text('Hapus'),
              ),
            ],
          ),
        );
        if (!mounted || !_sameUser || confirmed != true) {
          return;
        }
        await MenuService.delete(owner: _owner!, menu: menu);
      } else {
        await MenuService.setAvailability(
          owner: _owner!,
          menu: menu,
          tersedia: available,
        );
      }
      if (mounted && _sameUser) {
        _message(
          available == null
              ? 'Menu berhasil dihapus.'
              : 'Ketersediaan diperbarui.',
        );
      }
    } catch (_) {
      if (mounted && _sameUser) {
        _message('Perubahan belum terkonfirmasi. Periksa daftar terbaru.');
      }
    } finally {
      if (mounted && _sameUser) {
        await _load();
        if (mounted) {
          setState(() => _busy = false);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppHeader(title: const Text('Kelola Menu')),
      drawer: const AppDrawer(),
      bottomNavigationBar: const KantinBottomNav(currentIndex: 1),
      body: SellerMenuBackground(child: _content()),
      floatingActionButton: _editable
          ? FloatingActionButton.extended(
              onPressed: () => _open(null),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Tambah Menu'),
            )
          : null,
    );
  }

  Widget _content() {
    if (_loading) {
      return const AppLoading(message: 'Memuat menu kantin...');
    }
    if (_error != null) {
      return AppErrorState(message: _error!, onRetry: _sameUser ? _load : null);
    }
    final data = _data;
    final kantin = data?.kantin;
    if (data == null || kantin == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Belum ada kantin yang dapat kamu kelola.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final query = _search.text.trim().toLowerCase();
    final menus = data.menus
        .where(
          (m) =>
              (_category == null || m.kategori == _category) &&
              m.nama.toLowerCase().contains(query),
        )
        .toList();
    final available = data.menus.where((m) => m.tersedia).length;

    return RefreshIndicator(
      onRefresh: _busy ? () async {} : _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 110),
        children: [
          AppDecoratedCard(
            variant: AppCardVariant.maroon,
            showPattern: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  kantin.nama,
                  style: AppTypography.sectionTitle.copyWith(
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Atur katalog makanan dan minuman kantinmu.',
                  style: AppTypography.description.copyWith(
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(child: _stat(data.menus.length, 'Total menu')),
                    const SizedBox(width: 10),
                    Expanded(child: _stat(available, 'Tersedia')),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _stat(data.menus.length - available, 'Habis'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (!kantin.isApproved) ...[
            const SizedBox(height: 14),
            const AppDecoratedCard(
              variant: AppCardVariant.peach,
              child: Row(
                children: [
                  Icon(Icons.lock_outline, color: AppTheme.primary),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Kantin nonaktif. Menu hanya dapat dilihat sampai kantin diaktifkan kembali.',
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search_rounded),
              hintText: 'Cari menu...',
              filled: true,
              fillColor: Colors.white,
              suffixIcon: query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Hapus pencarian',
                      onPressed: () {
                        _search.clear();
                        setState(() {});
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _chip(null, 'Semua'),
              for (final category in MenuCategory.values)
                _chip(category, category.label),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              const Expanded(
                child: Text('Daftar Menu', style: AppTypography.sectionTitle),
              ),
              Text('${menus.length} menu', style: AppTypography.description),
            ],
          ),
          const SizedBox(height: 12),
          if (menus.isEmpty)
            AppDecoratedCard(
              showBorder: true,
              child: Column(
                children: [
                  const Icon(
                    Icons.restaurant_menu_rounded,
                    size: 42,
                    color: AppTheme.primary,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    data.menus.isEmpty
                        ? 'Belum ada menu'
                        : 'Menu tidak ditemukan',
                    style: AppTypography.cardTitle,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    data.menus.isEmpty
                        ? 'Tambahkan menu pertamamu.'
                        : 'Coba kata kunci atau kategori lain.',
                    textAlign: TextAlign.center,
                    style: AppTypography.description,
                  ),
                ],
              ),
            ),
          for (final menu in menus) ...[
            _menuCard(menu),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }

  Widget _stat(int value, String label) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        '$value',
        style: AppTypography.pageTitle.copyWith(color: Colors.white),
      ),
      Text(label, style: AppTypography.caption.copyWith(color: Colors.white)),
    ],
  );

  Widget _chip(MenuCategory? category, String label) {
    final selected = _category == category;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: AppTheme.tint,
      backgroundColor: Colors.white,
      labelStyle: TextStyle(
        color: selected ? AppTheme.primary : AppTheme.textSecondary,
      ),
      onSelected: (_) => setState(() => _category = category),
    );
  }

  Widget _menuCard(MenuModel menu) => AppDecoratedCard(
    showBorder: true,
    showShadow: true,
    padding: const EdgeInsets.all(14),
    child: Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: AppNetworkImage(
                path: menu.imageUrl,
                type: AppImageType.menu,
                width: 88,
                height: 88,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    menu.kategori.label,
                    style: AppTypography.caption.copyWith(
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  Text(
                    menu.nama,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.cardTitle,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    MenuModel.rupiah(menu.harga),
                    style: AppTypography.price.copyWith(color: AppTheme.accent),
                  ),
                  const SizedBox(height: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: menu.tersedia ? AppTheme.sage : AppTheme.softBlush,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      menu.tersedia ? 'Tersedia' : 'Tidak tersedia',
                      style: AppTypography.caption.copyWith(
                        color: menu.tersedia
                            ? AppTheme.success
                            : AppTheme.error,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Divider(),
        Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  Switch(
                    value: menu.tersedia,
                    thumbColor: const WidgetStatePropertyAll(Colors.white),
                    trackColor: WidgetStateProperty.resolveWith(
                      (states) => states.contains(WidgetState.selected)
                          ? AppTheme.success
                          : AppTheme.divider,
                    ),
                    onChanged: _editable
                        ? (v) => _mutate(menu, available: v)
                        : null,
                  ),
                  const Expanded(
                    child: Text('Tersedia', style: AppTypography.caption),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Edit menu',
              onPressed: _editable ? () => _open(menu) : null,
              icon: const Icon(Icons.edit_outlined),
              color: AppTheme.primary,
            ),
            IconButton(
              tooltip: 'Hapus menu',
              onPressed: _editable ? () => _mutate(menu) : null,
              icon: const Icon(Icons.delete_outline_rounded),
              color: AppTheme.error,
            ),
          ],
        ),
      ],
    ),
  );
}
