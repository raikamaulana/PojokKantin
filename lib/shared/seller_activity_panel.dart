import 'dart:async';
import 'package:flutter/material.dart';

import '../core/app_gradients.dart';
import '../core/app_typography.dart';
import '../core/models/seller_order_model.dart';
import '../core/services/auth_service.dart';
import '../core/services/seller_order_service.dart';
import '../core/theme.dart';
import '../features/pesanan/seller_orders_page.dart';
import 'app_decorated_card.dart';

/// Account-scoped snapshot, refreshed while the host is active.
class SellerActivityWatch extends ChangeNotifier with WidgetsBindingObserver {
  SellerActivityWatch({this.waitingOnly = false}) {
    WidgetsBinding.instance.addObserver(this);
    _auth = AuthService.authStateChanges.listen(
      (_) => unawaited(refresh()),
      onError: (Object _) {},
    );
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      final state = WidgetsBinding.instance.lifecycleState;
      if (state == null || state == AppLifecycleState.resumed) {
        unawaited(refresh());
      }
    });
    unawaited(refresh());
  }

  final bool waitingOnly;
  List<SellerOrder> orders = const [];
  bool waiting = false, failed = false;
  String? _owner;
  bool _disposed = false, _loading = false;
  int _generation = 0;
  Timer? _timer;
  StreamSubscription<dynamic>? _auth;

  bool get valid => _owner != null && _owner == AuthService.currentUser?.id;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(refresh());
    }
  }

  Future<void> refresh() async {
    if (_disposed) {
      return;
    }
    final owner = AuthService.currentUser?.id;
    if (owner != _owner) {
      _generation++;
      _owner = owner;
      orders = const [];
      waiting = false;
      failed = false;
      _loading = false;
      notifyListeners();
    }
    if (owner == null || _loading) {
      return;
    }
    _loading = true;
    final request = ++_generation;
    try {
      if (waitingOnly) {
        final result = await SellerOrderService.hasWaiting(
          owner,
        ).timeout(const Duration(seconds: 20));
        if (!_disposed && request == _generation && valid) {
          waiting = result;
          failed = false;
          notifyListeners();
        }
      } else {
        final result = await SellerOrderService.list(
          owner,
          history: false,
        ).timeout(const Duration(seconds: 20));
        if (!_disposed && request == _generation && valid) {
          orders = result;
          failed = false;
          notifyListeners();
        }
      }
    } catch (_) {
      if (!_disposed && request == _generation && valid) {
        failed = true;
        notifyListeners();
      }
    } finally {
      if (!_disposed && request == _generation) {
        _loading = false;
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _timer?.cancel();
    _auth?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

class SellerWaitingIcon extends StatefulWidget {
  const SellerWaitingIcon({super.key, required this.selected});
  final bool selected;

  @override
  State<SellerWaitingIcon> createState() => _SellerWaitingIconState();
}

class _SellerWaitingIconState extends State<SellerWaitingIcon> {
  late final SellerActivityWatch _watch;
  @override
  void initState() {
    super.initState();
    _watch = SellerActivityWatch(waitingOnly: true);
  }

  @override
  void dispose() {
    _watch.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _watch,
    builder: (context, _) => Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(
          widget.selected ? Icons.receipt_long : Icons.receipt_long_outlined,
        ),
        if (_watch.valid && _watch.waiting)
          Positioned(
            top: -3,
            right: -5,
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: const Color(0xFFF44336),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1.4),
              ),
            ),
          ),
      ],
    ),
  );
}

class SellerActivityPanel extends StatefulWidget {
  const SellerActivityPanel({super.key});
  @override
  State<SellerActivityPanel> createState() => _SellerActivityPanelState();
}

class _SellerActivityPanelState extends State<SellerActivityPanel> {
  late final SellerActivityWatch _watch;
  String? _selected;
  bool _expanded = false;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _watch = SellerActivityWatch();
  }

  @override
  void dispose() {
    _watch.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String _status(SellerOrder order) =>
      order.pendingRefund ? 'Menunggu refund' : order.status.label;

  Future<void> _open(SellerOrder order) async {
    final owner = AuthService.currentUser?.id;
    if (owner == null || !_watch.valid) {
      return;
    }
    setState(() => _expanded = false);
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => SellerOrderDetailPage(owner: owner, order: order),
      ),
    );
    if (mounted) {
      await _watch.refresh();
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _watch,
    builder: (context, _) {
      final orders = _watch.valid ? _watch.orders : <SellerOrder>[];
      if (orders.isEmpty) {
        if (!_watch.valid || !_watch.failed) {
          return const SizedBox.shrink();
        }
        return TextButton.icon(
          onPressed: _watch.refresh,
          icon: const Icon(Icons.refresh),
          label: const Text('Gagal memperbarui aktivitas. Coba lagi.'),
        );
      }
      final selected = orders.firstWhere(
        (o) => o.id == _selected,
        orElse: () => orders.first,
      );
      final rowHeight = MediaQuery.textScalerOf(context).scale(42) + 18;
      final compact =
          MediaQuery.sizeOf(context).height < 580 ||
          MediaQuery.textScalerOf(context).scale(1) > 1.4;
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 5, 16, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_expanded && orders.length > 1 && !compact) ...[
              _selector(orders, selected, rowHeight),
              const SizedBox(height: 5),
            ],
            AppDecoratedCard(
              variant: AppCardVariant.maroon,
              showAbstract: true,
              overlayColor: Colors.white,
              radius: 17,
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.receipt_long,
                        color: Colors.white,
                        size: 26,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: InkWell(
                          onTap: () => _open(selected),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _status(selected),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.cardTitle.copyWith(
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                '#${selected.shortId} • ${selected.kantinName}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.caption.copyWith(
                                  color: Colors.white70,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      IconButton(
                        color: Colors.white,
                        tooltip: 'Buka detail pesanan',
                        onPressed: () => _open(selected),
                        icon: const Icon(Icons.chevron_right),
                      ),
                      if (orders.length > 1)
                        TextButton(
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () async {
                            if (compact) {
                              final owner = AuthService.currentUser?.id;
                              final id = await showModalBottomSheet<String>(
                                context: context,
                                showDragHandle: true,
                                builder: (sheetContext) =>
                                    StreamBuilder<dynamic>(
                                      stream: AuthService.authStateChanges,
                                      builder: (context, snapshot) {
                                        if (owner == null ||
                                            AuthService.currentUser?.id !=
                                                owner) {
                                          return const SafeArea(
                                            child: Padding(
                                              padding: EdgeInsets.all(16),
                                              child: Text(
                                                'Sesi pengguna berubah.',
                                              ),
                                            ),
                                          );
                                        }
                                        return SafeArea(
                                          child: Padding(
                                            padding: const EdgeInsets.all(12),
                                            child: _selector(
                                              orders,
                                              selected,
                                              rowHeight,
                                              onSelect: (id) => Navigator.pop(
                                                sheetContext,
                                                id,
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                              );
                              if (mounted &&
                                  id != null &&
                                  _watch.valid &&
                                  AuthService.currentUser?.id == owner) {
                                setState(() => _selected = id);
                              }
                            } else {
                              setState(() => _expanded = !_expanded);
                            }
                          },
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('${orders.length}'),
                              Icon(
                                _expanded && !compact
                                    ? Icons.expand_more
                                    : Icons.expand_less,
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  if (!selected.pendingRefund)
                    Row(
                      children: [
                        for (final status in [
                          SellerOrderStatus.waiting,
                          SellerOrderStatus.processing,
                          SellerOrderStatus.ready,
                        ])
                          Expanded(
                            child: Container(
                              margin: const EdgeInsets.symmetric(horizontal: 2),
                              height: 5,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(4),
                                color: selected.status.index >= status.index
                                    ? Colors.white
                                    : Colors.white.withValues(alpha: 0.25),
                              ),
                            ),
                          ),
                      ],
                    )
                  else
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Selesaikan pengembalian dana.',
                        style: TextStyle(color: Colors.white70),
                      ),
                    ),
                  if (_watch.failed)
                    const Text(
                      'Data terakhir • gagal memperbarui',
                      style: TextStyle(color: Colors.white70),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget _selector(
    List<SellerOrder> orders,
    SellerOrder selected,
    double rowHeight, {
    ValueChanged<String>? onSelect,
  }) => AppDecoratedCard(
    radius: 16,
    padding: const EdgeInsets.all(6),
    showBorder: true,
    child: SizedBox(
      height: rowHeight * (orders.length > 1 ? 2 : 1),
      child: Scrollbar(
        controller: onSelect == null ? _scroll : null,
        thumbVisibility: onSelect == null && orders.length > 2,
        interactive: onSelect == null,
        child: ListView.builder(
          controller: onSelect == null ? _scroll : null,
          primary: false,
          itemExtent: rowHeight,
          itemCount: orders.length,
          itemBuilder: (_, i) {
            final order = orders[i];
            return ListTile(
              dense: true,
              selected: selected.id == order.id,
              selectedTileColor: AppTheme.softBlush,
              title: Text(
                _status(order),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                '#${order.shortId} • ${order.kantinName}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: selected.id == order.id
                  ? const Icon(Icons.check, color: AppTheme.primary)
                  : null,
              onTap: () {
                if (onSelect != null) {
                  onSelect(order.id);
                } else {
                  setState(() {
                    _selected = order.id;
                    _expanded = false;
                  });
                }
              },
            );
          },
        ),
      ),
    ),
  );
}
