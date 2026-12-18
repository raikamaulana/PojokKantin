import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_gradients.dart';
import '../../core/app_typography.dart';
import '../../core/models/buyer_order_model.dart';
import '../../core/models/menu_model.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/buyer_order_service.dart';
import '../../core/theme.dart';
import '../../shared/app_decorated_card.dart';
import '../../shared/app_header.dart';
import '../menu/catalog_background.dart';

class DetailPesananPage extends StatefulWidget {
  const DetailPesananPage({super.key});

  @override
  State<DetailPesananPage> createState() => _DetailPesananPageState();
}

class _DetailPesananPageState extends State<DetailPesananPage>
    with WidgetsBindingObserver {
  final _owner = AuthService.currentUser?.id;
  String? _id;
  BuyerOrderDetail? _detail;
  bool _initialized = false, _loading = true, _failed = false, _busy = false;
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
          _detail = null;
          _loading = false;
          _failed = true;
        });
      }
    }, onError: (Object _) {});
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      final state = WidgetsBinding.instance.lifecycleState;
      if (mounted &&
          _same &&
          !_loading &&
          !_busy &&
          (_detail?.order.isActive ?? true) &&
          ModalRoute.of(context)?.isCurrent == true &&
          (state == null || state == AppLifecycleState.resumed)) {
        unawaited(_load());
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) {
      return;
    }
    _initialized = true;
    final arg = ModalRoute.of(context)?.settings.arguments;
    if (!_same ||
        arg is! String ||
        !RegExp(
          r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
        ).hasMatch(arg)) {
      _loading = false;
      _failed = true;
      return;
    }
    _id = arg;
    unawaited(_load());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        mounted &&
        _same &&
        !_loading &&
        !_busy &&
        ModalRoute.of(context)?.isCurrent == true) {
      unawaited(_load());
    }
  }

  @override
  void dispose() {
    _generation++;
    _auth?.cancel();
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _load() async {
    final owner = _owner;
    final id = _id;
    if (!mounted || !_same || owner == null || id == null) {
      return;
    }
    final request = ++_generation;
    setState(() => _loading = true);
    try {
      final detail = await BuyerOrderService.detail(
        owner,
        id,
      ).timeout(const Duration(seconds: 20));
      if (mounted && _same && request == _generation) {
        setState(() {
          _detail = detail;
          _failed = false;
        });
      }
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

  Future<void> _cancel(BuyerOrder order) async {
    final owner = _owner;
    if (owner == null ||
        !_same ||
        _loading ||
        _busy ||
        _failed ||
        !order.canCancel) {
      return;
    }
    setState(() => _busy = true);
    try {
      final reason = await showDialog<String>(
        context: context,
        builder: (_) => const _CancelDialog(),
      );
      if (!mounted || !_same || reason == null) {
        return;
      }
      await BuyerOrderService.cancel(
        owner,
        order.id,
        reason,
      ).timeout(const Duration(seconds: 25));
      if (mounted && _same) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pesanan berhasil dibatalkan.')),
        );
      }
    } on PostgrestException catch (error) {
      if (mounted && _same) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error.code == 'P0001'
                  ? error.message
                  : 'Pembatalan belum terkonfirmasi. Periksa status pesanan.',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted && _same) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Pembatalan belum terkonfirmasi. Periksa status terbaru.',
            ),
          ),
        );
      }
    } finally {
      if (mounted && _same) {
        await _load();
        if (mounted && _same) {
          setState(() => _busy = false);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _same ? _detail : null;
    final order = data?.order;
    return Scaffold(
      appBar: AppHeader(
        title: const Text('Detail Pesanan'),
        actions: [
          if (_same && _id != null)
            IconButton(
              tooltip: 'Perbarui status',
              onPressed: _loading || _busy ? null : _load,
              icon: const Icon(Icons.refresh_rounded),
            ),
        ],
      ),
      body: CatalogBackground(
        child: RefreshIndicator(
          onRefresh: _busy ? () async {} : _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              if (_loading || _busy) const LinearProgressIndicator(),
              if (_failed) ...[
                const SizedBox(height: 10),
                Text(
                  data == null
                      ? 'Pesanan tidak dapat dimuat atau tidak tersedia.'
                      : 'Data terakhir. Gagal memperbarui status.',
                  style: AppTypography.caption.copyWith(color: AppTheme.error),
                ),
              ],
              if (data == null || order == null) ...[
                const SizedBox(height: 16),
                AppDecoratedCard(
                  showBorder: true,
                  child: Text(
                    !_same
                        ? 'Sesi pengguna tidak tersedia.'
                        : _id == null
                        ? 'Buka detail dari daftar pesanan.'
                        : _loading
                        ? 'Memuat pesanan...'
                        : 'Periksa koneksi dan coba lagi.',
                    textAlign: TextAlign.center,
                  ),
                ),
                if (_same && _id != null && !_loading)
                  TextButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Coba lagi'),
                  ),
              ] else ...[
                _statusCard(order),
                const SizedBox(height: 12),
                if (order.canPickup && !_failed) ...[
                  _notice(
                    'Boleh langsung diambil!',
                    'Pesanan sudah siap. Kamu tidak perlu menunggu hingga jam ambil pesanan.',
                    Icons.check_circle_outline,
                    AppTheme.success,
                    AppTheme.sage,
                  ),
                  const SizedBox(height: 12),
                ],
                if (order.status == BuyerOrderStatus.cancelled) ...[
                  _notice(
                    order.pendingRefund
                        ? 'Menunggu pengembalian dana'
                        : order.payment == BuyerPaymentStatus.refunded
                        ? 'Dana telah dikembalikan'
                        : 'Pesanan dibatalkan',
                    order.pendingRefund
                        ? 'Penjual perlu mengembalikan dana secara manual. Status diperbarui setelah penjual mengonfirmasi.'
                        : order.payment == BuyerPaymentStatus.refunded
                        ? 'Penjual telah mengonfirmasi pengembalian dana.'
                        : 'Pesanan tidak dilanjutkan.',
                    order.pendingRefund
                        ? Icons.account_balance_wallet_outlined
                        : Icons.info_outline,
                    order.payment == BuyerPaymentStatus.refunded
                        ? AppTheme.success
                        : AppTheme.primary,
                    order.payment == BuyerPaymentStatus.refunded
                        ? AppTheme.sage
                        : AppTheme.softBlush,
                  ),
                  const SizedBox(height: 12),
                  _section('Pembatalan', [
                    Text(
                      order.cancelledByBuyer
                          ? 'Dibatalkan oleh pembeli'
                          : 'Dibatalkan oleh penjual',
                      style: AppTypography.caption,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      order.reason?.trim().isNotEmpty == true
                          ? order.reason!
                          : 'Alasan tidak tersedia.',
                      style: AppTypography.body,
                    ),
                  ]),
                  const SizedBox(height: 12),
                ],
                _section('Rincian pesanan', [
                  if (data.items.isEmpty)
                    const Text('Rincian menu belum tersedia.'),
                  for (final item in data.items) ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item.name, style: AppTypography.cardTitle),
                              Text(
                                '${item.quantity} × ${MenuModel.rupiah(item.unitPrice)}',
                                style: AppTypography.caption,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            MenuModel.rupiah(item.subtotal),
                            textAlign: TextAlign.end,
                            style: AppTypography.body,
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 22),
                  ],
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Total pesanan',
                          style: AppTypography.cardTitle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          MenuModel.rupiah(order.total),
                          textAlign: TextAlign.end,
                          style: AppTypography.price.copyWith(
                            color: AppTheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ]),
                const SizedBox(height: 12),
                _section('Pembayaran', [
                  _info('Metode pembayaran', order.methodLabel),
                  _info('Status pembayaran', order.payment.label),
                  const Text(
                    'Pembayaran dan refund dikonfirmasi oleh penjual setelah dana diterima atau dikembalikan secara manual.',
                    style: AppTypography.caption,
                  ),
                ]),
                if (order.note?.trim().isNotEmpty == true) ...[
                  const SizedBox(height: 12),
                  _section('Catatan pesanan', [
                    Text(order.note!, style: AppTypography.body),
                  ]),
                ],
                const SizedBox(height: 12),
                _section('Riwayat aktivitas', [
                  for (final event in order.timeline)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.check_circle_outline,
                            size: 18,
                            color: AppTheme.primary,
                          ),
                          const SizedBox(width: 10),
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
                  const Divider(),
                  const Text('ID pesanan', style: AppTypography.caption),
                  SelectableText(order.id, style: AppTypography.caption),
                ]),
                if (order.canCancel) ...[
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.error,
                    ),
                    onPressed: _loading || _busy || _failed
                        ? null
                        : () => _cancel(order),
                    icon: const Icon(Icons.cancel_outlined),
                    label: const Text('Batalkan pesanan'),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Text(
                      'Pembatalan oleh pembeli hanya tersedia sebelum pesanan diterima penjual.',
                      textAlign: TextAlign.center,
                      style: AppTypography.caption,
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _statusCard(BuyerOrder order) {
    final step = switch (order.status) {
      BuyerOrderStatus.waiting => 1,
      BuyerOrderStatus.processing => 2,
      BuyerOrderStatus.ready => 3,
      BuyerOrderStatus.completed => 4,
      BuyerOrderStatus.cancelled => 0,
    };
    return AppDecoratedCard(
      variant: AppCardVariant.maroon,
      showAbstract: true,
      overlayColor: Colors.white,
      overlayOpacity: 0.17,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '#${order.shortId}',
            style: AppTypography.caption.copyWith(color: Colors.white70),
          ),
          const SizedBox(height: 5),
          Text(
            order.displayStatus,
            style: AppTypography.sectionTitle.copyWith(color: Colors.white),
          ),
          const SizedBox(height: 8),
          Text(
            order.kantinName,
            style: AppTypography.cardTitle.copyWith(color: Colors.white),
          ),
          const SizedBox(height: 5),
          Text(
            'Jam ambil pesanan: ${BuyerOrder.wib(order.pickup)}',
            style: AppTypography.caption.copyWith(color: Colors.white70),
          ),
          if (step > 0) ...[
            const SizedBox(height: 16),
            Semantics(
              label: 'Tahap $step dari 4',
              child: Row(
                children: [
                  for (var i = 1; i <= 4; i++)
                    Expanded(
                      child: Container(
                        height: 5,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(5),
                          color: i <= step
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.28),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final label in ['Menunggu', 'Diproses', 'Siap', 'Selesai'])
                  Expanded(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: AppTypography.caption.copyWith(
                        color: Colors.white70,
                        fontSize: 10,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _notice(
    String title,
    String message,
    IconData icon,
    Color color,
    Color bg,
  ) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color, size: 24),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppTypography.cardTitle.copyWith(color: color),
              ),
              const SizedBox(height: 4),
              Text(message, style: AppTypography.description),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _section(String title, List<Widget> children) => AppDecoratedCard(
    showBorder: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: AppTypography.sectionTitle),
        const SizedBox(height: 12),
        ...children,
      ],
    ),
  );

  Widget _info(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTypography.caption),
        Text(value, style: AppTypography.body),
      ],
    ),
  );
}

class _CancelDialog extends StatefulWidget {
  const _CancelDialog();
  @override
  State<_CancelDialog> createState() => _CancelDialogState();
}

class _CancelDialogState extends State<_CancelDialog> {
  String _reason = '';
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Batalkan pesanan?'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Pesanan hanya dapat dibatalkan jika penjual belum menerimanya.',
          ),
          const SizedBox(height: 12),
          TextField(
            minLines: 2,
            maxLines: 4,
            maxLength: 500,
            decoration: const InputDecoration(labelText: 'Alasan wajib diisi'),
            onChanged: (value) => setState(() => _reason = value),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Kembali'),
      ),
      FilledButton(
        style: FilledButton.styleFrom(backgroundColor: AppTheme.error),
        onPressed: _reason.trim().isEmpty
            ? null
            : () => Navigator.pop(context, _reason.trim()),
        child: const Text('Batalkan pesanan'),
      ),
    ],
  );
}
