import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/app_gradients.dart';
import '../../core/app_typography.dart';
import '../../core/models/admin_order_monitor_model.dart';
import '../../core/models/buyer_order_model.dart';
import '../../core/models/menu_model.dart';
import '../../core/services/admin_order_monitor_service.dart';
import '../../core/services/auth_service.dart';
import '../../core/theme.dart';
import '../../shared/app_decorated_card.dart';
import '../../shared/app_drawer.dart';
import '../../shared/app_header.dart';
import '../../shared/notification_bell.dart';
import '../menu/catalog_background.dart';

class AdminOrderMonitorPage extends StatefulWidget {
  const AdminOrderMonitorPage({super.key});

  @override
  State<AdminOrderMonitorPage> createState() => _AdminOrderMonitorPageState();
}

class _AdminOrderMonitorPageState extends State<AdminOrderMonitorPage> {
  final _owner = AuthService.currentUser?.id;
  final _searchController = TextEditingController();
  StreamSubscription<dynamic>? _auth;
  AdminOrderPeriod _period = AdminOrderPeriod.today;
  String _status = 'all', _payment = 'all', _search = '';
  List<AdminOrderRow> _rows = [];
  AdminOrderSummary? _summary;
  int _generation = 0;
  bool _loading = true, _more = false, _failed = false;

  bool get _same => _owner != null && AuthService.currentUser?.id == _owner;

  @override
  void initState() {
    super.initState();
    _auth = AuthService.authStateChanges.listen((_) {
      if (mounted && !_same) {
        _generation++;
        setState(() {
          _rows = [];
          _summary = null;
          _loading = false;
          _more = false;
        });
      }
    }, onError: (Object _) {});
    unawaited(_load());
  }

  @override
  void dispose() {
    _generation++;
    _auth?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load({bool more = false}) async {
    final owner = _owner;
    if (!mounted || owner == null || !_same) {
      return;
    }
    if (more && (_loading || !_more || _rows.isEmpty)) {
      return;
    }
    final generation = ++_generation;
    final cursor = more ? _rows.last.order : null;
    setState(() {
      _loading = true;
      _failed = false;
      if (!more) {
        _rows = [];
        _summary = null;
        _more = false;
      }
    });
    try {
      final response = await AdminOrderMonitorService.list(
        owner,
        period: _period,
        status: _status,
        payment: _payment,
        search: _search,
        after: cursor,
      );
      if (!mounted || !_same || generation != _generation) {
        return;
      }
      setState(() {
        final seen = _rows.map((row) => row.order.id).toSet();
        _rows = [
          ..._rows,
          ...response.rows.where((row) => seen.add(row.order.id)),
        ];
        _summary = response.summary;
        _more = response.hasMore;
      });
    } catch (_) {
      if (mounted && _same && generation == _generation) {
        setState(() {
          // Clear cached privileged data on an access failure or network error.
          _rows = [];
          _summary = null;
          _more = false;
          _failed = true;
        });
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loading = false);
      }
    }
  }

  void _applySearch() {
    _search = _searchController.text.trim();
    unawaited(_load());
  }

  Future<void> _open(AdminOrderRow row) async {
    if (!_same) {
      return;
    }
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => _AdminOrderDetailPage(orderId: row.order.id),
      ),
    );
    if (mounted && _same) {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final summary = _same ? _summary : null;
    return Scaffold(
      appBar: AppHeader(
        title: const Text('Monitoring Transaksi'),
        actions: [NotificationBell(onReturn: _load)],
      ),
      drawer: const AppDrawer(),
      body: CatalogBackground(
        child: !_same
            ? const Center(child: Text('Sesi pengguna tidak tersedia.'))
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  children: [
                    AppDecoratedCard(
                      variant: AppCardVariant.maroon,
                      showAbstract: true,
                      overlayColor: Colors.white,
                      overlayOpacity: 0.17,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.receipt_long_outlined,
                            color: Colors.white,
                            size: 32,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Transaksi Kantin',
                            style: AppTypography.sectionTitle.copyWith(
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Pantau pesanan, pembayaran dan refund seluruh kantin. Akses hanya baca.',
                            style: AppTypography.caption.copyWith(
                              color: Colors.white70,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Nilai pesanan selesai & lunas',
                            style: AppTypography.caption.copyWith(
                              color: Colors.white70,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            summary == null
                                ? '—'
                                : MenuModel.rupiah(summary.completedValue),
                            style: AppTypography.statistic.copyWith(
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Berdasarkan tanggal pesanan dan filter aktif.',
                            style: AppTypography.caption.copyWith(
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    _filters(),
                    if (_loading) ...[
                      const SizedBox(height: 12),
                      const LinearProgressIndicator(),
                    ],
                    if (_failed) ...[
                      const SizedBox(height: 12),
                      AppDecoratedCard(
                        showBorder: true,
                        child: Column(
                          children: [
                            const Text(
                              'Gagal memuat transaksi. Periksa koneksi dan hak akses admin.',
                            ),
                            TextButton(
                              onPressed: _loading ? null : _load,
                              child: const Text('Coba lagi'),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (summary != null) ...[
                      const SizedBox(height: 14),
                      _statistics(summary),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Daftar Transaksi',
                              style: AppTypography.sectionTitle,
                            ),
                          ),
                          Text(
                            '${summary.total} pesanan',
                            style: AppTypography.caption,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (_rows.isEmpty)
                        const AppDecoratedCard(
                          showBorder: true,
                          child: Text(
                            'Tidak ada transaksi yang cocok dengan filter.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      for (final row in _rows)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _orderCard(row),
                        ),
                      if (_more)
                        OutlinedButton(
                          onPressed: _loading ? null : () => _load(more: true),
                          child: const Text('Muat lebih banyak'),
                        ),
                    ],
                  ],
                ),
              ),
      ),
    );
  }

  Widget _filters() => AppDecoratedCard(
    showBorder: true,
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Filter transaksi', style: AppTypography.cardTitle),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final period in AdminOrderPeriod.values)
              ChoiceChip(
                label: Text(period.label),
                selected: _period == period,
                selectedColor: AppTheme.tint,
                onSelected: (_) {
                  if (_period != period) {
                    setState(() => _period = period);
                    unawaited(_load());
                  }
                },
              ),
          ],
        ),
        const SizedBox(height: 12),
        _dropdown(
          'Status pesanan',
          _status,
          {
            'all': 'Semua status',
            for (final s in BuyerOrderStatus.values) s.value: s.label,
          },
          (value) {
            setState(() => _status = value);
            unawaited(_load());
          },
        ),
        const SizedBox(height: 10),
        _dropdown(
          'Status pembayaran',
          _payment,
          {
            'all': 'Semua pembayaran',
            for (final p in BuyerPaymentStatus.values) p.value: p.label,
          },
          (value) {
            setState(() => _payment = value);
            unawaited(_load());
          },
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _searchController,
          maxLength: 100,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _applySearch(),
          decoration: InputDecoration(
            labelText: 'Kantin, pembeli, atau ID pesanan',
            counterText: '',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: IconButton(
              tooltip: 'Cari transaksi',
              onPressed: () {
                FocusScope.of(context).unfocus();
                _applySearch();
              },
              icon: const Icon(
                Icons.arrow_forward_rounded,
                color: AppTheme.primary,
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _dropdown(
    String label,
    String value,
    Map<String, String> choices,
    ValueChanged<String> onChanged,
  ) => InputDecorator(
    decoration: InputDecoration(
      labelText: label,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    ),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: value,
        isExpanded: true,
        items: choices.entries
            .map(
              (e) => DropdownMenuItem(
                value: e.key,
                child: Text(e.value, overflow: TextOverflow.ellipsis),
              ),
            )
            .toList(),
        onChanged: (next) {
          if (next != null && next != value) {
            onChanged(next);
          }
        },
      ),
    ),
  );

  Widget _statistics(AdminOrderSummary s) => Column(
    children: [
      Row(
        children: [
          Expanded(
            child: _stat(
              'Aktif',
              s.active,
              Icons.pending_actions_outlined,
              AppCardVariant.peach,
              AppTheme.deepMaroon,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _stat(
              'Selesai',
              s.completed,
              Icons.check_circle_outline,
              AppCardVariant.sage,
              AppTheme.success,
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: _stat(
              'Dibatalkan',
              s.cancelled,
              Icons.cancel_outlined,
              AppCardVariant.blush,
              AppTheme.error,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _stat(
              'Menunggu refund',
              s.pendingRefund,
              Icons.schedule_rounded,
              AppCardVariant.cream,
              const Color(0xFF946217),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      AppDecoratedCard(
        variant: AppCardVariant.white,
        showBorder: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _value(
              'Estimasi dana menunggu refund',
              MenuModel.rupiah(s.pendingRefundValue),
            ),
            const Divider(),
            _value('Refund dikonfirmasi', '${s.refunded} pesanan'),
          ],
        ),
      ),
    ],
  );

  Widget _stat(
    String label,
    int count,
    IconData icon,
    AppCardVariant variant,
    Color color,
  ) => AppDecoratedCard(
    variant: variant,
    padding: const EdgeInsets.all(12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color),
        const SizedBox(height: 6),
        Text('$count', style: AppTypography.statistic.copyWith(color: color)),
        Text(label, style: AppTypography.caption.copyWith(color: color)),
      ],
    ),
  );

  Widget _orderCard(AdminOrderRow row) {
    final o = row.order;
    return AppDecoratedCard(
      showBorder: true,
      onTap: () => _open(row),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('#${o.shortId}', style: AppTypography.caption),
              _statusPill(o),
            ],
          ),
          const SizedBox(height: 8),
          Text(o.kantinName, style: AppTypography.cardTitle),
          const SizedBox(height: 4),
          Text(row.buyerName, style: AppTypography.body),
          Text(BuyerOrder.wib(o.created), style: AppTypography.caption),
          const SizedBox(height: 6),
          Text(
            '${o.methodLabel} • ${o.payment.label}',
            style: AppTypography.caption,
          ),
          const Divider(height: 20),
          Row(
            children: [
              Expanded(
                child: Text(
                  MenuModel.rupiah(o.total),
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

Color _statusColor(BuyerOrder o) => switch (o.status) {
  BuyerOrderStatus.waiting => const Color(0xFF946217),
  BuyerOrderStatus.processing => AppTheme.primary,
  BuyerOrderStatus.ready || BuyerOrderStatus.completed => AppTheme.success,
  BuyerOrderStatus.cancelled =>
    o.pendingRefund
        ? const Color(0xFF946217)
        : o.payment == BuyerPaymentStatus.refunded
        ? AppTheme.success
        : AppTheme.error,
};

Widget _statusPill(BuyerOrder o) {
  final color = _statusColor(o);
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      o.displayStatus,
      style: AppTypography.caption.copyWith(
        color: color,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

Widget _value(String label, String value) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 4),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: Text(label, style: AppTypography.caption)),
      const SizedBox(width: 8),
      Expanded(
        child: Text(value, textAlign: TextAlign.end, style: AppTypography.body),
      ),
    ],
  ),
);

class _AdminOrderDetailPage extends StatefulWidget {
  const _AdminOrderDetailPage({required this.orderId});
  final String orderId;
  @override
  State<_AdminOrderDetailPage> createState() => _AdminOrderDetailPageState();
}

class _AdminOrderDetailPageState extends State<_AdminOrderDetailPage> {
  final _owner = AuthService.currentUser?.id;
  StreamSubscription<dynamic>? _auth;
  AdminOrderDetail? _detail;
  bool _loading = true, _failed = false;
  int _generation = 0;
  bool get _same => _owner != null && AuthService.currentUser?.id == _owner;

  @override
  void initState() {
    super.initState();
    _auth = AuthService.authStateChanges.listen((_) {
      if (mounted && !_same) {
        _generation++;
        setState(() {
          _detail = null;
          _loading = false;
        });
      }
    }, onError: (Object _) {});
    unawaited(_load());
  }

  @override
  void dispose() {
    _generation++;
    _auth?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final owner = _owner;
    if (!mounted || !_same || owner == null) {
      return;
    }
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _failed = false;
      _detail = null;
    });
    try {
      final data = await AdminOrderMonitorService.detail(owner, widget.orderId);
      if (mounted && _same && generation == _generation) {
        setState(() => _detail = data);
      }
    } catch (_) {
      if (mounted && _same && generation == _generation) {
        setState(() => _failed = true);
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = _same ? _detail : null;
    final o = detail?.row.order;
    return Scaffold(
      appBar: AppHeader(
        title: const Text('Detail Transaksi'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: _loading || !_same ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: CatalogBackground(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              if (_loading) const LinearProgressIndicator(),
              if (detail == null || o == null)
                AppDecoratedCard(
                  showBorder: true,
                  child: Column(
                    children: [
                      Text(
                        !_same
                            ? 'Sesi pengguna tidak tersedia.'
                            : _failed
                            ? 'Gagal memuat transaksi atau akses ditolak.'
                            : 'Memuat transaksi...',
                      ),
                      if (_failed && _same)
                        TextButton(
                          onPressed: _load,
                          child: const Text('Coba lagi'),
                        ),
                    ],
                  ),
                )
              else ...[
                AppDecoratedCard(
                  variant: AppCardVariant.maroon,
                  showAbstract: true,
                  overlayColor: Colors.white,
                  overlayOpacity: .17,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '#${o.shortId}',
                        style: AppTypography.caption.copyWith(
                          color: Colors.white70,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        o.displayStatus,
                        style: AppTypography.sectionTitle.copyWith(
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        o.kantinName,
                        style: AppTypography.cardTitle.copyWith(
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        MenuModel.rupiah(o.total),
                        style: AppTypography.statistic.copyWith(
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _section('Informasi transaksi', [
                  _value('Pembeli', detail.row.buyerName),
                  _value('Waktu pesan', BuyerOrder.wib(o.created)),
                  _value('Target pengambilan', BuyerOrder.wib(o.pickup)),
                  const Divider(),
                  const Text('ID pesanan', style: AppTypography.caption),
                  SelectableText(o.id, style: AppTypography.body),
                  const SizedBox(height: 8),
                  const Text('ID pembeli', style: AppTypography.caption),
                  SelectableText(detail.row.buyerId, style: AppTypography.body),
                ]),
                const SizedBox(height: 12),
                _section('Rincian menu', [
                  if (detail.items.isEmpty)
                    const Text('Rincian menu tidak tersedia.'),
                  for (final item in detail.items) ...[
                    _value(
                      '${item.name}\n${item.quantity} × ${MenuModel.rupiah(item.unitPrice)}',
                      MenuModel.rupiah(item.subtotal),
                    ),
                    const Divider(),
                  ],
                  _value('Total transaksi', MenuModel.rupiah(o.total)),
                ]),
                const SizedBox(height: 12),
                _section('Pembayaran dan refund', [
                  _value('Metode', o.methodLabel),
                  _value('Status pembayaran', o.payment.label),
                  if (o.paidAt != null)
                    _value('Dikonfirmasi pada', BuyerOrder.wib(o.paidAt)),
                  if (detail.paidBy != null)
                    _value('ID konfirmasi pembayaran', detail.paidBy!),
                  if (o.refundedAt != null)
                    _value('Refund dikonfirmasi', BuyerOrder.wib(o.refundedAt)),
                  if (detail.refundedBy != null)
                    _value('ID konfirmasi refund', detail.refundedBy!),
                  if (o.pendingRefund)
                    const Text(
                      'Dana masih menunggu pengembalian oleh penjual.',
                      style: AppTypography.caption,
                    ),
                  const Text(
                    'Status ini merupakan konfirmasi manual penjual, bukan bukti transfer bank.',
                    style: AppTypography.caption,
                  ),
                ]),
                if (o.status == BuyerOrderStatus.cancelled) ...[
                  const SizedBox(height: 12),
                  _section('Pembatalan', [
                    _value(
                      'Oleh',
                      o.cancelledByBuyer
                          ? 'Pembeli'
                          : 'Penjual / pihak berwenang',
                    ),
                    if (detail.cancelledBy != null)
                      _value('ID pembatal', detail.cancelledBy!),
                    Text(
                      o.reason ?? 'Alasan tidak tersedia.',
                      style: AppTypography.body,
                    ),
                  ]),
                ],
                if (o.note?.trim().isNotEmpty == true) ...[
                  const SizedBox(height: 12),
                  _section('Catatan pesanan', [
                    Text(o.note!, style: AppTypography.body),
                  ]),
                ],
                const SizedBox(height: 12),
                _section('Riwayat aktivitas', [
                  for (final event in o.timeline)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.check_circle_outline,
                            color: AppTheme.primary,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  event.label,
                                  style: AppTypography.cardTitle,
                                ),
                                Text(
                                  BuyerOrder.wib(event.at),
                                  style: AppTypography.caption,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ]),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _section(String title, List<Widget> children) => AppDecoratedCard(
    showBorder: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: AppTypography.sectionTitle),
        const SizedBox(height: 10),
        ...children,
      ],
    ),
  );
}
