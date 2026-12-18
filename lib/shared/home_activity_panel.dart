import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_gradients.dart';
import '../core/app_typography.dart';
import '../core/models/active_order_model.dart';
import '../core/models/cart_model.dart';
import '../core/models/menu_model.dart';
import '../core/route_names.dart';
import '../core/services/active_order_service.dart';
import '../core/services/auth_service.dart';
import '../core/services/cart_service.dart';
import '../core/theme.dart';
import 'app_decorated_card.dart';
import 'cart_snapshot_builder.dart';

class _Activity {
  const _Activity({
    required this.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.order,
    this.retry = false,
  });

  final String key, title, subtitle;
  final IconData icon;
  final ActiveOrderModel? order;
  final bool retry;
}

/// One selected activity with a bounded selector for other cart/orders.
class HomeActivityPanel extends StatefulWidget {
  const HomeActivityPanel({super.key, required this.availableHeight});
  final double availableHeight;

  @override
  State<HomeActivityPanel> createState() => _HomeActivityPanelState();
}

class _HomeActivityPanelState extends State<HomeActivityPanel>
    with WidgetsBindingObserver {
  String? _owner, _selected;
  List<ActiveOrderModel> _orders = [];
  bool _expanded = false, _failed = false, _loading = false;
  int _request = 0;
  final _selectorScroll = ScrollController();
  Timer? _timer;
  StreamSubscription<dynamic>? _auth;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    CartService.revision.addListener(_onCartChanged);
    _auth = AuthService.authStateChanges.listen((_) {
      if (mounted && _owner != AuthService.currentUser?.id) {
        unawaited(_load());
      }
    }, onError: (Object _) {});
    unawaited(_load());
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      final current = WidgetsBinding.instance.lifecycleState;
      if (mounted &&
          !_loading &&
          ModalRoute.of(context)?.isCurrent == true &&
          (current == null || current == AppLifecycleState.resumed)) {
        unawaited(_load());
      }
    });
  }

  void _onCartChanged() {
    if (mounted) {
      unawaited(_load());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (mounted && state == AppLifecycleState.resumed) {
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    if (!mounted) {
      return;
    }
    final owner = AuthService.currentUser?.id;
    final request = ++_request;
    setState(() {
      if (_owner != owner) {
        _orders = [];
        _selected = null;
        _expanded = false;
        _failed = false;
        _owner = owner;
      }
      _loading = owner != null;
    });
    if (owner == null) {
      return;
    }
    try {
      final orders = await ActiveOrderService.list(
        owner,
      ).timeout(const Duration(seconds: 20));
      if (!mounted ||
          request != _request ||
          AuthService.currentUser?.id != owner) {
        return;
      }
      setState(() {
        _orders = orders;
        _failed = false;
      });
    } catch (_) {
      if (mounted &&
          request == _request &&
          AuthService.currentUser?.id == owner) {
        // Retain same-account snapshots with an explicit stale warning.
        setState(() => _failed = true);
      }
    } finally {
      if (mounted && request == _request) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  void dispose() {
    _request++;
    _selectorScroll.dispose();
    _timer?.cancel();
    _auth?.cancel();
    CartService.revision.removeListener(_onCartChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  List<_Activity> _activities(CartData? cart) {
    if (_owner == null || AuthService.currentUser?.id != _owner) {
      return [];
    }
    return [
      for (final order in _orders)
        _Activity(
          key: order.id,
          title: order.status.label,
          subtitle: order.kantinName,
          icon: Icons.receipt_long_outlined,
          order: order,
        ),
      if (cart != null && cart.entries.isNotEmpty)
        _Activity(
          key: 'cart',
          title: 'Masih ada menu di keranjang',
          subtitle: '${cart.itemCount} pcs • ${cart.kantinIds.length} kantin',
          icon: Icons.shopping_cart_outlined,
        ),
      if (_failed && _orders.isEmpty)
        const _Activity(
          key: 'retry',
          title: 'Pesanan belum dapat diperbarui',
          subtitle: 'Ketuk untuk memuat ulang',
          icon: Icons.refresh_rounded,
          retry: true,
        ),
    ];
  }

  void _open(_Activity activity) {
    final owner = _owner;
    if (owner == null || AuthService.currentUser?.id != owner) {
      return;
    }
    setState(() => _expanded = false);
    if (activity.retry) {
      unawaited(_load());
      return;
    }
    final order = activity.order;
    if (order == null) {
      Navigator.pushNamed(context, AppRoutes.keranjang);
      return;
    }
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => _OrderActivitySheet(owner: owner, order: order),
      ).whenComplete(() {
        if (mounted) {
          unawaited(_load());
        }
      }),
    );
  }

  _Activity _choose(List<_Activity> activities) {
    for (final activity in activities) {
      if (activity.key == _selected) {
        return activity;
      }
    }
    return activities.first;
  }

  @override
  Widget build(BuildContext context) {
    return CartSnapshotBuilder(
      builder: (context, cart) {
        final activities = _activities(cart);
        if (activities.isEmpty) {
          return const SizedBox.shrink();
        }
        final selected = _choose(activities);
        final multiple = activities.length > 1;
        final ready =
            !_failed && selected.order?.status == ActiveOrderStatus.ready;
        final compact =
            widget.availableHeight <
            MediaQuery.textScalerOf(context).scale(310);
        final showReadyNotice =
            ready &&
            widget.availableHeight >=
                MediaQuery.textScalerOf(context).scale(180);
        return SafeArea(
          top: false,
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
            child: Align(
              alignment: Alignment.center,
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_expanded && multiple && !compact) ...[
                      _selector(activities, selected),
                      const SizedBox(height: 6),
                    ],
                    AppDecoratedCard(
                      variant: AppCardVariant.maroon,
                      showPattern: true,
                      overlayColor: Colors.white,
                      overlayOpacity: 0.14,
                      showShadow: true,
                      radius: 18,
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Semantics(
                                  button: true,
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(12),
                                    onTap: () => _open(selected),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 42,
                                          height: 42,
                                          decoration: BoxDecoration(
                                            color: Colors.white.withValues(
                                              alpha: 0.16,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              13,
                                            ),
                                          ),
                                          child: Icon(
                                            selected.icon,
                                            color: Colors.white,
                                            size: 23,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                selected.title,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: AppTypography.cardTitle
                                                    .copyWith(
                                                      color: Colors.white,
                                                    ),
                                              ),
                                              const SizedBox(height: 3),
                                              Text(
                                                ready && !showReadyNotice
                                                    ? 'Boleh langsung diambil!'
                                                    : selected.subtitle,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: AppTypography.caption
                                                    .copyWith(
                                                      color: Colors.white70,
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const Icon(
                                          Icons.chevron_right_rounded,
                                          color: Colors.white,
                                          size: 20,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              if (multiple) ...[
                                const SizedBox(width: 6),
                                Semantics(
                                  button: true,
                                  label:
                                      'Pilih satu dari ${activities.length} aktivitas',
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(12),
                                    onTap: () {
                                      if (compact) {
                                        unawaited(
                                          _showCompactSelector(
                                            activities,
                                            selected,
                                          ),
                                        );
                                      } else {
                                        setState(() => _expanded = !_expanded);
                                      }
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 9,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.17,
                                        ),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            '${activities.length}',
                                            style: AppTypography.cardTitle
                                                .copyWith(color: Colors.white),
                                          ),
                                          Icon(
                                            _expanded && !compact
                                                ? Icons
                                                      .keyboard_arrow_down_rounded
                                                : Icons
                                                      .keyboard_arrow_up_rounded,
                                            color: Colors.white,
                                            size: 21,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          if (selected.order != null) ...[
                            const SizedBox(height: 8),
                            _OrderProgress(
                              step: selected.order!.status.step,
                              dark: true,
                            ),
                            if (showReadyNotice) ...[
                              const SizedBox(height: 6),
                              const _ReadyPickupNotice(compact: true),
                            ],
                            if (_failed) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Status terakhir • koneksi belum diperbarui',
                                style: AppTypography.caption.copyWith(
                                  color: Colors.white70,
                                ),
                              ),
                            ],
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _showCompactSelector(
    List<_Activity> items,
    _Activity selected,
  ) async {
    final owner = _owner;
    final chosen = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: StreamBuilder<dynamic>(
          stream: AuthService.authStateChanges,
          builder: (context, snapshot) {
            if (owner == null || AuthService.currentUser?.id != owner) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Sesi pengguna berubah.'),
              );
            }
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: _selector(
                items,
                selected,
                onSelect: (key) => Navigator.pop(sheetContext, key),
              ),
            );
          },
        ),
      ),
    );
    if (mounted &&
        chosen != null &&
        owner != null &&
        owner == AuthService.currentUser?.id) {
      setState(() {
        _selected = chosen;
        _expanded = false;
      });
    }
  }

  Widget _selector(
    List<_Activity> items,
    _Activity selected, {
    ValueChanged<String>? onSelect,
  }) {
    final scroll = onSelect == null ? _selectorScroll : null;
    final rowHeight = MediaQuery.textScalerOf(context).scale(46) + 14;
    final visible = items.length == 1 ? 1 : 2;
    final desiredHeight = rowHeight * visible + (visible - 1) * 4;
    final listHeight = onSelect == null
        ? desiredHeight.clamp(0.0, widget.availableHeight * 0.45).toDouble()
        : desiredHeight;
    return AppDecoratedCard(
      showBorder: true,
      showShadow: true,
      radius: 18,
      padding: const EdgeInsets.all(8),
      child: SizedBox(
        height: listHeight,
        child: Scrollbar(
          controller: scroll,
          thumbVisibility:
              scroll != null &&
              (items.length > 2 || listHeight < desiredHeight),
          interactive: scroll != null,
          child: ListView.separated(
            controller: scroll,
            primary: false,
            itemCount: items.length,
            separatorBuilder: (_, index) => const SizedBox(height: 4),
            itemBuilder: (context, index) {
              final activity = items[index];
              final active = selected.key == activity.key;
              return SizedBox(
                height: rowHeight,
                child: Material(
                  color: active ? AppTheme.softBlush : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () {
                      if (onSelect != null) {
                        onSelect(activity.key);
                      } else {
                        setState(() {
                          _selected = activity.key;
                          _expanded = false;
                        });
                      }
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            activity.icon,
                            size: 21,
                            color: AppTheme.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  activity.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.cardTitle,
                                ),
                                Text(
                                  activity.subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.caption,
                                ),
                              ],
                            ),
                          ),
                          if (active)
                            const Icon(
                              Icons.check_circle_outline,
                              color: AppTheme.primary,
                              size: 20,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _OrderProgress extends StatelessWidget {
  const _OrderProgress({required this.step, required this.dark});
  final int step;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Tahap $step dari 3',
      child: Row(
        children: [
          for (var i = 1; i <= 3; i++) ...[
            if (i > 1) const SizedBox(width: 5),
            Expanded(
              child: Container(
                height: 5,
                decoration: BoxDecoration(
                  color: i <= step
                      ? (dark ? Colors.white : AppTheme.primary)
                      : (dark
                            ? Colors.white.withValues(alpha: 0.24)
                            : AppTheme.softBlush),
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The pickup time is a target, not a restriction once the seller marks ready.
class _ReadyPickupNotice extends StatelessWidget {
  const _ReadyPickupNotice({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    const foreground = Color(0xFF23653D);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 12,
        vertical: compact ? 5 : 10,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFE7F5E9),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            Icons.check_circle_outline_rounded,
            color: foreground,
            size: compact ? 17 : 23,
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              compact
                  ? 'Boleh langsung diambil!'
                  : 'Boleh langsung diambil tanpa menunggu jam pengambilan.',
              style:
                  (compact ? AppTypography.caption : AppTypography.description)
                      .copyWith(color: foreground, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

/// Read-only preview while the complete buyer order detail is still in phase 8.5.
class _OrderActivitySheet extends StatefulWidget {
  const _OrderActivitySheet({required this.owner, required this.order});
  final String owner;
  final ActiveOrderModel order;

  @override
  State<_OrderActivitySheet> createState() => _OrderActivitySheetState();
}

class _OrderActivitySheetState extends State<_OrderActivitySheet> {
  late Future<ActiveOrderModel?> _future;
  Timer? _poll;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _future = _fetch();
    _poll = Timer.periodic(const Duration(seconds: 15), (_) {
      final state = WidgetsBinding.instance.lifecycleState;
      if (mounted &&
          !_refreshing &&
          (state == null || state == AppLifecycleState.resumed) &&
          AuthService.currentUser?.id == widget.owner &&
          ModalRoute.of(context)?.isCurrent == true) {
        _refresh();
      }
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  void _refresh() {
    if (!mounted || _refreshing) {
      return;
    }
    setState(() => _future = _fetch());
  }

  Future<ActiveOrderModel?> _fetch() async {
    _refreshing = true;
    try {
      final list = await ActiveOrderService.list(
        widget.owner,
      ).timeout(const Duration(seconds: 20));
      for (final order in list) {
        if (order.id == widget.order.id) {
          return order;
        }
      }
      return null;
    } finally {
      _refreshing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: FractionallySizedBox(
        heightFactor: 0.65,
        child: StreamBuilder<dynamic>(
          stream: AuthService.authStateChanges,
          builder: (context, auth) {
            if (AuthService.currentUser?.id != widget.owner) {
              return const Center(child: Text('Sesi pengguna berubah.'));
            }
            return FutureBuilder<ActiveOrderModel?>(
              future: _future,
              builder: (context, snapshot) {
                final order = snapshot.data;
                return ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    const Text(
                      'Pantau Pesanan',
                      style: AppTypography.sectionTitle,
                    ),
                    const SizedBox(height: 16),
                    if (snapshot.connectionState != ConnectionState.done &&
                        order == null)
                      const Center(child: CircularProgressIndicator())
                    else if (snapshot.hasError)
                      const Text(
                        'Gagal memuat status pesanan. Periksa koneksi.',
                      )
                    else if (order == null)
                      const Text(
                        'Pesanan tidak lagi berada dalam daftar pesanan aktif.',
                      )
                    else
                      AppDecoratedCard(
                        variant: AppCardVariant.blush,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              order.status.label,
                              style: AppTypography.sectionTitle,
                            ),
                            const SizedBox(height: 8),
                            _OrderProgress(
                              step: order.status.step,
                              dark: false,
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Menunggu • Diproses • Siap diambil',
                              style: AppTypography.caption,
                            ),
                            if (order.status == ActiveOrderStatus.ready) ...[
                              const SizedBox(height: 12),
                              const _ReadyPickupNotice(),
                            ],
                            const Divider(height: 28),
                            Text(
                              order.kantinName,
                              style: AppTypography.cardTitle,
                            ),
                            Text(
                              'Target pengambilan: ${order.pickupLabel}',
                              style: AppTypography.description,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              MenuModel.rupiah(order.total),
                              style: AppTypography.price,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'ID pesanan: ${order.id}',
                              style: AppTypography.caption,
                            ),
                          ],
                        ),
                      ),
                    if (snapshot.connectionState == ConnectionState.waiting &&
                        order != null) ...[
                      const SizedBox(height: 8),
                      const LinearProgressIndicator(),
                    ],
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed:
                          snapshot.connectionState == ConnectionState.waiting
                          ? null
                          : _refresh,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Perbarui status'),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}
