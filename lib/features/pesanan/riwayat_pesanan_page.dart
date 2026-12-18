import 'dart:async';
import 'package:flutter/material.dart';

import '../../core/app_gradients.dart';
import '../../core/app_typography.dart';
import '../../core/models/buyer_order_model.dart';
import '../../core/models/menu_model.dart';
import '../../core/route_names.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/buyer_order_service.dart';
import '../../core/theme.dart';
import '../../shared/app_bottom_nav.dart';
import '../../shared/app_decorated_card.dart';
import '../../shared/app_drawer.dart';
import '../../shared/app_header.dart';
import '../../shared/notification_bell.dart';
import '../menu/catalog_background.dart';

class RiwayatPesananPage extends StatefulWidget {
  const RiwayatPesananPage({super.key});

  @override
  State<RiwayatPesananPage> createState() => _RiwayatPesananPageState();
}

class _RiwayatPesananPageState extends State<RiwayatPesananPage>
    with WidgetsBindingObserver {
  final _owner = AuthService.currentUser?.id;
  BuyerOrderFilter _filter = BuyerOrderFilter.active;
  List<BuyerOrder> _orders = [];
  bool _loading = true, _loaded = false, _failed = false, _hasMore = false;
  bool _expanded = false;
  int _generation = 0;
  Timer? _timer;
  StreamSubscription<dynamic>? _auth;

  bool get _same => _owner != null && AuthService.currentUser?.id == _owner;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _auth = AuthService.authStateChanges.listen((_) {
      if (mounted && !_same) {
        _generation++;
        setState(() {
          _orders = [];
          _loaded = false;
          _loading = false;
          _hasMore = false;
          _failed = true;
        });
      }
    }, onError: (Object _) {});
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      final state = WidgetsBinding.instance.lifecycleState;
      if (mounted &&
          _same &&
          !_loading &&
          !_expanded &&
          (_filter == BuyerOrderFilter.active ||
              _filter == BuyerOrderFilter.all) &&
          ModalRoute.of(context)?.isCurrent == true &&
          (state == null || state == AppLifecycleState.resumed)) {
        unawaited(_load());
      }
    });
    unawaited(_load());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        mounted &&
        _same &&
        !_loading &&
        !_expanded &&
        ModalRoute.of(context)?.isCurrent == true) {
      unawaited(_load());
    }
  }

  @override
  void dispose() {
    _generation++;
    _timer?.cancel();
    _auth?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _load({bool more = false}) async {
    final owner = _owner;
    if (!mounted || owner == null || !_same) {
      if (mounted) {
        setState(() => _loading = false);
      }
      return;
    }
    if (more && (_loading || !_hasMore || _orders.isEmpty)) {
      return;
    }
    final cursor = more ? _orders.last : null;
    final request = ++_generation;
    final filter = _filter;
    setState(() => _loading = true);
    try {
      final page = await BuyerOrderService.list(
        owner,
        filter,
        after: cursor,
      ).timeout(const Duration(seconds: 20));
      if (!mounted || !_same || request != _generation) {
        return;
      }
      setState(() {
        if (more) {
          final ids = _orders.map((order) => order.id).toSet();
          _orders = [..._orders, ...page.orders.where((o) => ids.add(o.id))];
        } else {
          _orders = page.orders;
        }
        _expanded = more;
        _loaded = true;
        _failed = false;
        _hasMore = page.hasMore;
      });
    } catch (_) {
      if (mounted && _same && request == _generation) {
        setState(() => _failed = true);
      }
    } finally {
      if (mounted && request == _generation) {
        setState(() => _loading = false);
      }
    }
  }

  void _select(BuyerOrderFilter filter) {
    if (filter == _filter) {
      return;
    }
    setState(() {
      _filter = filter;
      _orders = [];
      _loaded = false;
      _hasMore = false;
      _failed = false;
      _expanded = false;
    });
    unawaited(_load());
  }

  Future<void> _open(BuyerOrder order) async {
    await Navigator.pushNamed(
      context,
      AppRoutes.pesananDetail,
      arguments: order.id,
    );
    if (mounted && _same) {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppHeader(
      title: const Text('Riwayat Pesanan'),
      actions: [NotificationBell(onReturn: _load)],
    ),
    drawer: const AppDrawer(),
    bottomNavigationBar: const AppBottomNav(currentIndex: 1),
    body: CatalogBackground(
      child: !_same
          ? const Center(child: Text('Sesi pengguna tidak tersedia.'))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                itemCount: _orders.length + 2,
                itemBuilder: (context, i) {
                  if (i == 0) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AppDecoratedCard(
                          variant: AppCardVariant.maroon,
                          showAbstract: true,
                          overlayColor: Colors.white,
                          overlayOpacity: 0.17,
                          child: Row(
                            children: [
                              const Icon(
                                Icons.receipt_long_rounded,
                                color: Colors.white,
                                size: 32,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Pesanan Saya',
                                      style: AppTypography.sectionTitle
                                          .copyWith(color: Colors.white),
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      'Pantau pesanan dan riwayat transaksi kantinmu.',
                                      style: AppTypography.caption.copyWith(
                                        color: Colors.white70,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            for (final filter in BuyerOrderFilter.values)
                              ChoiceChip(
                                label: Text(filter.label),
                                selected: filter == _filter,
                                selectedColor: AppTheme.tint,
                                onSelected: (_) => _select(filter),
                              ),
                          ],
                        ),
                        if (_loading) ...[
                          const SizedBox(height: 8),
                          const LinearProgressIndicator(),
                        ],
                        if (_failed) ...[
                          const SizedBox(height: 8),
                          Text(
                            _loaded
                                ? 'Data terakhir. Gagal memperbarui pesanan.'
                                : 'Gagal memuat pesanan. Periksa koneksi.',
                            style: AppTypography.caption.copyWith(
                              color: AppTheme.error,
                            ),
                          ),
                          TextButton.icon(
                            onPressed: _loading ? null : _load,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Coba lagi'),
                          ),
                        ],
                        const SizedBox(height: 12),
                      ],
                    );
                  }
                  if (i == _orders.length + 1) {
                    if (_orders.isEmpty) {
                      return AppDecoratedCard(
                        showBorder: true,
                        child: Column(
                          children: [
                            const Icon(
                              Icons.receipt_long_outlined,
                              size: 40,
                              color: AppTheme.primary,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _loading
                                  ? 'Memuat pesanan...'
                                  : _failed
                                  ? 'Pesanan belum tersedia.'
                                  : 'Belum ada pesanan pada kategori ini.',
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 12),
                            if (!_loading &&
                                !_failed &&
                                _filter != BuyerOrderFilter.all)
                              TextButton(
                                onPressed: () => _select(BuyerOrderFilter.all),
                                child: const Text('Lihat semua pesanan'),
                              ),
                            if (!_loading &&
                                !_failed &&
                                _filter == BuyerOrderFilter.all)
                              OutlinedButton(
                                onPressed: () => Navigator.pushNamed(
                                  context,
                                  AppRoutes.home,
                                ),
                                child: const Text('Cari menu kantin'),
                              ),
                          ],
                        ),
                      );
                    }
                    if (_hasMore) {
                      return OutlinedButton(
                        onPressed: _loading ? null : () => _load(more: true),
                        child: const Text('Muat lebih banyak'),
                      );
                    }
                    return const SizedBox.shrink();
                  }
                  final order = _orders[i - 1];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _OrderCard(
                      order: order,
                      fresh: !_failed,
                      onTap: () => _open(order),
                    ),
                  );
                },
              ),
            ),
    ),
  );
}

Color buyerStatusColor(BuyerOrder order) => switch (order.status) {
  BuyerOrderStatus.waiting => const Color(0xFF946217),
  BuyerOrderStatus.processing => AppTheme.primary,
  BuyerOrderStatus.ready || BuyerOrderStatus.completed => AppTheme.success,
  BuyerOrderStatus.cancelled =>
    order.pendingRefund
        ? const Color(0xFF946217)
        : order.payment == BuyerPaymentStatus.refunded
        ? AppTheme.success
        : AppTheme.error,
};

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.fresh,
    required this.onTap,
  });
  final BuyerOrder order;
  final bool fresh;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = buyerStatusColor(order);
    return AppDecoratedCard(
      showBorder: true,
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('#${order.shortId}', style: AppTypography.caption),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  order.displayStatus,
                  style: AppTypography.caption.copyWith(
                    color: color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(Icons.storefront_outlined, color: AppTheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(order.kantinName, style: AppTypography.cardTitle),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Dipesan: ${BuyerOrder.wib(order.created)}',
            style: AppTypography.caption,
          ),
          if (order.isActive && !order.pendingRefund)
            Text(
              'Target ambil: ${BuyerOrder.wib(order.pickup)}',
              style: AppTypography.caption,
            ),
          const SizedBox(height: 6),
          Text(
            '${order.methodLabel} • ${order.payment.label}',
            style: AppTypography.description,
          ),
          if (order.canPickup && fresh) ...[
            const SizedBox(height: 8),
            const Text(
              'Boleh langsung diambil!',
              style: TextStyle(
                color: AppTheme.success,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const Divider(height: 22),
          Row(
            children: [
              Expanded(
                child: Text(
                  MenuModel.rupiah(order.total),
                  style: AppTypography.price.copyWith(color: AppTheme.primary),
                ),
              ),
              const Text('Detail', style: AppTypography.caption),
              const Icon(Icons.chevron_right, color: AppTheme.primary),
            ],
          ),
        ],
      ),
    );
  }
}
