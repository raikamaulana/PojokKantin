import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/app_gradients.dart';
import '../../core/app_typography.dart';
import '../../core/models/cart_model.dart';
import '../../core/models/image_config.dart';
import '../../core/models/menu_model.dart';
import '../../core/route_names.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/cart_service.dart';
import '../../core/theme.dart';
import '../../shared/app_bottom_nav.dart';
import '../../shared/app_decorated_card.dart';
import '../../shared/app_drawer.dart';
import '../../shared/app_empty_state.dart';
import '../../shared/app_error_state.dart';
import '../../shared/app_header.dart';
import '../../shared/app_loading.dart';
import '../../shared/app_network_image.dart';
import '../menu/catalog_background.dart';

class KeranjangPage extends StatefulWidget {
  const KeranjangPage({super.key});

  @override
  State<KeranjangPage> createState() => _KeranjangPageState();
}

class _KeranjangPageState extends State<KeranjangPage>
    with WidgetsBindingObserver {
  final _owner = AuthService.currentUser?.id;
  final _summaryScroll = ScrollController();
  CartReview? _review;
  String? _error;
  bool _loading = true, _busy = false, _refreshing = false;
  int _request = 0;
  Timer? _timer;
  StreamSubscription<dynamic>? _auth;

  bool get _same => _owner != null && AuthService.currentUser?.id == _owner;
  bool get _enabled => _same && !_busy && !_refreshing && !_loading;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    CartService.revision.addListener(_onChanged);
    _auth = AuthService.authStateChanges.listen((_) {
      if (mounted && !_same) {
        _request++;
        setState(() {
          _review = null;
          _loading = false;
          _refreshing = false;
          _error = 'Sesi pengguna berubah.';
        });
      }
    }, onError: (Object _) {});
    unawaited(_load());
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      final state = WidgetsBinding.instance.lifecycleState;
      if (mounted &&
          _enabled &&
          ModalRoute.of(context)?.isCurrent == true &&
          (state == null || state == AppLifecycleState.resumed)) {
        unawaited(_load(quiet: true));
      }
    });
  }

  @override
  void dispose() {
    _summaryScroll.dispose();
    _timer?.cancel();
    _auth?.cancel();
    CartService.revision.removeListener(_onChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        mounted &&
        _enabled &&
        ModalRoute.of(context)?.isCurrent == true) {
      unawaited(_load(quiet: true));
    }
  }

  void _onChanged() {
    if (mounted && _same && !_busy) {
      unawaited(_load(quiet: true));
    }
  }

  Future<void> _load({bool quiet = false}) async {
    if (!mounted || !_same) {
      return;
    }
    final request = ++_request;
    setState(() {
      _refreshing = true;
      if (!quiet) {
        _loading = true;
      }
      _error = null;
    });
    try {
      final data = await CartService.review(_owner!);
      if (!mounted || !_same || request != _request) {
        return;
      }
      setState(() => _review = data);
    } on CartException catch (e) {
      if (mounted && _same && request == _request) {
        setState(() {
          _review = null;
          _error = e.message;
        });
      }
    } catch (_) {
      if (mounted && _same && request == _request) {
        setState(() {
          _review = null;
          _error = 'Gagal memeriksa keranjang. Periksa koneksi internet.';
        });
      }
    } finally {
      if (mounted && request == _request) {
        setState(() {
          _loading = false;
          _refreshing = false;
        });
      }
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _mutate(Future<void> Function() action) async {
    if (!_enabled) {
      return;
    }
    setState(() => _busy = true);
    try {
      await action();
    } on CartException catch (e) {
      if (mounted && _same) {
        _message(e.message);
      }
    } catch (_) {
      if (mounted && _same) {
        _message('Perubahan belum terkonfirmasi. Periksa keranjang kembali.');
      }
    } finally {
      if (mounted && _same) {
        await _load(quiet: true);
      }
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _clear() async {
    if (!_enabled) {
      return;
    }
    if (_review?.pendingKantinIds.isNotEmpty == true) {
      _message('Periksa checkout tertunda sebelum mengosongkan keranjang.');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Kosongkan keranjang?'),
        content: const Text('Semua menu dalam keranjang akan dihapus.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Kosongkan'),
          ),
        ],
      ),
    );
    if (mounted && _same && confirmed == true) {
      await _mutate(() => CartService.clear(_owner!));
    }
  }

  bool _pending(String kantinId) =>
      _review?.pendingKantinIds.contains(kantinId) ?? false;

  Future<void> _openCheckout(String kantinId) async {
    if (!_enabled ||
        (!_pending(kantinId) &&
            _review?.groupFor(kantinId)?.canCheckout != true)) {
      return;
    }
    await Navigator.pushNamed(context, AppRoutes.checkout, arguments: kantinId);
    if (mounted && _same) {
      await _load(quiet: true);
    }
  }

  Future<void> _openMenu(String id) async {
    if (!_enabled) {
      return;
    }
    await Navigator.pushNamed(context, AppRoutes.menuDetail, arguments: id);
    if (mounted && _same) {
      await _load(quiet: true);
    }
  }

  void _home() {
    Navigator.pushNamedAndRemoveUntil(
      context,
      AppRoutes.home,
      (route) => route.isFirst,
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _review;
    final hasItems = _same && data != null && data.lines.isNotEmpty;
    return Scaffold(
      appBar: AppHeader(
        title: const Text('Keranjang'),
        actions: [
          IconButton(
            tooltip: 'Kosongkan keranjang',
            onPressed: _enabled && (hasItems || _error != null) ? _clear : null,
            icon: const Icon(Icons.delete_sweep_outlined),
          ),
        ],
      ),
      drawer: const AppDrawer(),
      bottomNavigationBar: const AppBottomNav(currentIndex: 2),
      body: CatalogBackground(child: _body()),
    );
  }

  Widget _body() {
    if (!_same) {
      return const Center(child: Text('Sesi pengguna berubah.'));
    }
    if (_loading) {
      return const AppLoading(message: 'Memuat keranjang...');
    }
    if (_error != null) {
      return AppErrorState(message: _error!, onRetry: () => _load());
    }
    final data = _review;
    if (data == null || data.lines.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => _load(quiet: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          children: [
            AppEmptyState(
              icon: Icons.shopping_cart_outlined,
              title: 'Keranjang masih kosong',
              description:
                  'Pilih makanan atau minuman favoritmu dari kantin kampus.',
              actionLabel: 'Jelajahi Menu',
              onAction: _home,
            ),
          ],
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        // The summary reserves one row for one kantin, and at most two.
        final compact = constraints.maxHeight < 360;
        return Column(
          children: [
            if (_refreshing || _busy)
              const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () =>
                    _busy ? Future<void>.value() : _load(quiet: true),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                  children: [
                    const Text(
                      'Menu Pilihanmu',
                      style: AppTypography.sectionTitle,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${data.cart.itemCount} porsi dari ${data.groups.length} kantin',
                      style: AppTypography.description,
                    ),
                    const SizedBox(height: 16),
                    for (final group in data.groups) ...[
                      _group(group),
                      const SizedBox(height: 16),
                    ],
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _home,
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Tambah Menu Lain'),
                    ),
                  ],
                ),
              ),
            ),
            _summary(
              data,
              compact: compact,
              availableHeight: constraints.maxHeight,
            ),
          ],
        );
      },
    );
  }

  int _groupTotal(CartGroup group) => _pending(group.kantinId)
      ? group.lines.fold(
          0,
          (sum, line) => sum + line.saved.harga * line.saved.jumlah,
        )
      : group.total;

  Widget _group(CartGroup group) {
    final pending = _pending(group.kantinId);
    return AppDecoratedCard(
      showBorder: true,
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppDecoratedCard(
            variant: AppCardVariant.blush,
            showPattern: true,
            overlayOpacity: 0.06,
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(
                    Icons.storefront_outlined,
                    color: AppTheme.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(group.kantinName, style: AppTypography.cardTitle),
                      const SizedBox(height: 3),
                      Text(
                        '${group.itemCount} porsi • ${group.lines.length} menu',
                        style: AppTypography.caption,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: group.canCheckout && !pending
                        ? AppTheme.sage
                        : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    pending
                        ? 'Tertunda'
                        : group.canCheckout
                        ? 'Siap'
                        : (group.isKantinClosed ? 'Tutup' : 'Periksa'),
                    style: AppTypography.caption.copyWith(
                      color: group.canCheckout && !pending
                          ? AppTheme.success
                          : AppTheme.error,
                    ),
                  ),
                ),
              ],
            ),
          ),
          for (final line in group.lines) ...[
            const SizedBox(height: 10),
            _line(line),
          ],
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Row(
              children: [
                const Expanded(
                  child: Text('Subtotal kantin', style: AppTypography.caption),
                ),
                Text(
                  MenuModel.rupiah(_groupTotal(group)),
                  style: AppTypography.price.copyWith(color: AppTheme.accent),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _summary(
    CartReview data, {
    required bool compact,
    required double availableHeight,
  }) {
    final rowHeight = MediaQuery.textScalerOf(context).scale(60) + 12;
    final visibleRows = data.groups.length == 1 ? 1 : 2;
    final desiredHeight = rowHeight * visibleRows + (visibleRows - 1) * 5;
    final listHeight = desiredHeight
        .clamp(0.0, availableHeight * (compact ? 0.45 : 0.55))
        .toDouble();
    return Container(
      padding: EdgeInsets.fromLTRB(16, compact ? 4 : 10, 16, compact ? 4 : 10),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Color(0x14800000),
            blurRadius: 18,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!compact) ...[
            Row(
              children: [
                const Icon(
                  Icons.receipt_long_outlined,
                  color: AppTheme.primary,
                  size: 19,
                ),
                const SizedBox(width: 7),
                const Expanded(
                  child: Text(
                    'Checkout per kantin',
                    style: AppTypography.cardTitle,
                  ),
                ),
                if (data.groups.length > 2)
                  const Icon(
                    Icons.unfold_more_rounded,
                    color: AppTheme.primary,
                    size: 19,
                  ),
              ],
            ),
            const SizedBox(height: 6),
          ],
          SizedBox(
            height: listHeight,
            child: Scrollbar(
              controller: _summaryScroll,
              thumbVisibility:
                  desiredHeight > listHeight || data.groups.length > 2,
              child: ListView.separated(
                controller: _summaryScroll,
                primary: false,
                padding: const EdgeInsets.only(right: 5),
                itemCount: data.groups.length,
                separatorBuilder: (context, index) => const SizedBox(height: 5),
                itemBuilder: (context, index) => SizedBox(
                  height: rowHeight,
                  child: _summaryRow(data.groups[index]),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppTheme.softBlush,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Total Keranjang',
                        style: AppTypography.cardTitle,
                      ),
                      if (!compact)
                        const Text(
                          'Estimasi semua kantin',
                          style: AppTypography.caption,
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    MenuModel.rupiah(
                      data.groups.fold<int>(
                        0,
                        (sum, group) => sum + _groupTotal(group),
                      ),
                    ),
                    textAlign: TextAlign.end,
                    style: AppTypography.price.copyWith(
                      color: AppTheme.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(CartGroup group) {
    final pending = _pending(group.kantinId);
    final issue = pending
        ? 'Checkout belum terkonfirmasi'
        : group.checkoutIssue;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.tint,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  group.kantinName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.cardTitle,
                ),
                const SizedBox(height: 2),
                Text(
                  MenuModel.rupiah(_groupTotal(group)),
                  style: AppTypography.caption.copyWith(
                    color: AppTheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (issue != null)
                  Text(
                    issue,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption.copyWith(
                      color: AppTheme.error,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: _enabled && (pending || group.canCheckout)
                ? () => _openCheckout(group.kantinId)
                : null,
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(0, 38),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              tapTargetSize: MaterialTapTargetSize.padded,
            ),
            child: Text(pending ? 'Periksa' : 'Checkout'),
          ),
        ],
      ),
    );
  }

  Widget _line(CartLine line) {
    final saved = line.saved;
    final pending = _pending(saved.kantinId);
    final editable = _enabled && !pending;
    final menu = line.current?.menu;
    final issue = pending ? null : line.issue;
    final unitPrice = pending ? saved.harga : line.unitPrice;
    final subtotal = unitPrice * saved.jumlah;
    return AppDecoratedCard(
      showBorder: true,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                onTap: menu != null ? () => _openMenu(saved.menuId) : null,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: AppNetworkImage(
                    path: menu?.imageUrl ?? saved.imageUrl,
                    type: AppImageType.menu,
                    width: 76,
                    height: 76,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      menu?.nama ?? saved.nama,
                      style: AppTypography.cardTitle,
                    ),
                    const SizedBox(height: 4),
                    if (!pending && line.priceChanged)
                      Text(
                        MenuModel.rupiah(saved.harga),
                        style: AppTypography.caption.copyWith(
                          decoration: TextDecoration.lineThrough,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    Text(
                      MenuModel.rupiah(unitPrice),
                      style: AppTypography.price.copyWith(
                        color: AppTheme.accent,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Subtotal: ${MenuModel.rupiah(subtotal)}',
                      style: AppTypography.caption,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Hapus menu',
                onPressed: editable
                    ? () => _mutate(
                        () => CartService.remove(_owner!, saved.menuId),
                      )
                    : null,
                icon: const Icon(Icons.delete_outline_rounded),
                color: AppTheme.error,
              ),
            ],
          ),
          if (issue != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: AppTheme.softBlush,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                issue,
                style: AppTypography.caption.copyWith(color: AppTheme.error),
              ),
            ),
          ],
          if (!pending && line.priceChanged && line.available)
            TextButton(
              onPressed: editable
                  ? () => _mutate(
                      () => CartService.acceptPrice(
                        _owner!,
                        saved.menuId,
                        line.unitPrice,
                      ),
                    )
                  : null,
              child: const Text('Gunakan harga terbaru'),
            ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              IconButton(
                tooltip: 'Kurangi jumlah',
                onPressed: editable && saved.jumlah > 1
                    ? () => _mutate(
                        () => CartService.changeQuantity(
                          _owner!,
                          saved.menuId,
                          -1,
                        ),
                      )
                    : null,
                icon: const Icon(Icons.remove_circle_outline),
                color: AppTheme.primary,
              ),
              Text('${saved.jumlah}', style: AppTypography.cardTitle),
              IconButton(
                tooltip: 'Tambah jumlah',
                onPressed:
                    editable &&
                        line.available &&
                        !line.priceChanged &&
                        saved.jumlah < CartEntry.maxQuantity
                    ? () => _mutate(
                        () => CartService.changeQuantity(
                          _owner!,
                          saved.menuId,
                          1,
                        ),
                      )
                    : null,
                icon: const Icon(Icons.add_circle_outline),
                color: AppTheme.primary,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
