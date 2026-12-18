import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_gradients.dart';
import '../../core/app_typography.dart';
import '../../core/models/menu_model.dart';
import '../../core/models/seller_order_model.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/seller_order_service.dart';
import '../../core/theme.dart';
import '../../shared/app_decorated_card.dart';
import '../../shared/app_drawer.dart';
import '../../shared/app_header.dart';
import '../../shared/kantin_bottom_nav.dart';
import '../../shared/notification_bell.dart';
import '../menu/seller_menu_background.dart';

enum _Filter { all, waiting, processing, ready, refund, history }

extension on _Filter {
  String get label => switch (this) {
    _Filter.all => 'Aktif',
    _Filter.waiting => 'Menunggu',
    _Filter.processing => 'Diproses',
    _Filter.ready => 'Siap diambil',
    _Filter.refund => 'Refund',
    _Filter.history => 'Riwayat',
  };
  bool matches(SellerOrder order) => switch (this) {
    _Filter.all => true,
    _Filter.waiting => order.status == SellerOrderStatus.waiting,
    _Filter.processing => order.status == SellerOrderStatus.processing,
    _Filter.ready => order.status == SellerOrderStatus.ready,
    _Filter.refund => order.pendingRefund,
    _Filter.history => !order.status.active,
  };
}

Color _statusColor(SellerOrder order) => switch (order.status) {
  SellerOrderStatus.waiting => const Color(0xFF946217),
  SellerOrderStatus.processing => AppTheme.primary,
  SellerOrderStatus.ready ||
  SellerOrderStatus.completed => const Color(0xFF287247),
  SellerOrderStatus.cancelled =>
    order.pendingRefund ? const Color(0xFF946217) : AppTheme.error,
};

class SellerOrdersPage extends StatefulWidget {
  const SellerOrdersPage({super.key});

  @override
  State<SellerOrdersPage> createState() => _SellerOrdersPageState();
}

class _SellerOrdersPageState extends State<SellerOrdersPage>
    with WidgetsBindingObserver {
  final String? _owner = AuthService.currentUser?.id;
  List<SellerOrder> _orders = [];
  _Filter _filter = _Filter.all;
  bool _loading = true, _failed = false, _loaded = false;
  int _generation = 0;
  bool _handledArgument = false;
  Timer? _timer;
  StreamSubscription<dynamic>? _auth;

  bool get _sameUser => _owner != null && AuthService.currentUser?.id == _owner;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _auth = AuthService.authStateChanges.listen((_) {
      if (mounted && !_sameUser) {
        _generation++;
        setState(() {
          _orders = [];
          _loaded = false;
          _loading = false;
          _failed = true;
        });
      }
    }, onError: (Object _) {});
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      final state = WidgetsBinding.instance.lifecycleState;
      if (mounted &&
          !_loading &&
          _sameUser &&
          _filter != _Filter.history &&
          ModalRoute.of(context)?.isCurrent == true &&
          (state == null || state == AppLifecycleState.resumed)) {
        unawaited(_load());
      }
    });
    unawaited(_load());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_handledArgument) {
      return;
    }
    _handledArgument = true;
    final id = ModalRoute.of(context)?.settings.arguments;
    final owner = _owner;
    if (id is String && owner != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _sameUser) {
          unawaited(_openReferenced(owner, id));
        }
      });
    }
  }

  Future<void> _openReferenced(String owner, String id) async {
    try {
      final order = await SellerOrderService.findById(
        owner,
        id,
      ).timeout(const Duration(seconds: 20));
      if (!mounted || !_sameUser) {
        return;
      }
      if (order != null && ModalRoute.of(context)?.isCurrent == true) {
        await _open(order);
      } else if (order == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pesanan tidak lagi dapat diakses.')),
        );
      }
    } catch (_) {
      if (mounted && _sameUser) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal membuka pesanan terkait.')),
        );
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        mounted &&
        !_loading &&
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

  Future<void> _load() async {
    final owner = _owner;
    if (!mounted || owner == null || !_sameUser) {
      if (mounted) {
        setState(() => _loading = false);
      }
      return;
    }
    final request = ++_generation;
    final history = _filter == _Filter.history;
    setState(() => _loading = true);
    try {
      final orders = await SellerOrderService.list(
        owner,
        history: history,
      ).timeout(const Duration(seconds: 25));
      if (!mounted || !_sameUser || request != _generation) {
        return;
      }
      setState(() {
        _orders = orders;
        _loaded = true;
        _failed = false;
      });
    } catch (_) {
      if (mounted && _sameUser && request == _generation) {
        setState(() => _failed = true);
      }
    } finally {
      if (mounted && request == _generation) {
        setState(() => _loading = false);
      }
    }
  }

  void _select(_Filter filter) {
    final scopeChanged =
        (filter == _Filter.history) != (_filter == _Filter.history);
    setState(() {
      _filter = filter;
      if (scopeChanged) {
        _orders = [];
        _loaded = false;
        _failed = false;
      }
    });
    if (scopeChanged) {
      unawaited(_load());
    }
  }

  Future<void> _open(SellerOrder order) async {
    final owner = _owner;
    if (owner == null || !_sameUser) {
      return;
    }
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => SellerOrderDetailPage(owner: owner, order: order),
      ),
    );
    if (mounted && _sameUser) {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final orders = _sameUser
        ? _orders.where(_filter.matches).toList()
        : <SellerOrder>[];
    final isHistory = _filter == _Filter.history;
    final counts = [
      _orders.where(_Filter.waiting.matches).length,
      _orders.where(_Filter.processing.matches).length,
      _orders.where(_Filter.ready.matches).length,
    ];
    return Scaffold(
      appBar: AppHeader(
        title: const Text('Pesanan Masuk'),
        actions: [NotificationBell(orderOnly: true, onReturn: _load)],
      ),
      drawer: const AppDrawer(),
      bottomNavigationBar: _sameUser
          ? const KantinBottomNav(currentIndex: 2)
          : null,
      body: SellerMenuBackground(
        child: !_sameUser
            ? const Center(child: Text('Sesi pengguna tidak tersedia.'))
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  itemCount: 1 + (orders.isEmpty ? 1 : orders.length),
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AppDecoratedCard(
                            variant: AppCardVariant.maroon,
                            showAbstract: true,
                            overlayColor: Colors.white,
                            overlayOpacity: 0.17,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isHistory
                                      ? 'Riwayat pesanan'
                                      : 'Kelola pesanan',
                                  style: AppTypography.sectionTitle.copyWith(
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  isHistory
                                      ? 'Pesanan selesai dan dibatalkan.'
                                      : 'Terima, siapkan, dan serahkan pesanan.',
                                  style: AppTypography.caption.copyWith(
                                    color: Colors.white70,
                                  ),
                                ),
                                if (!isHistory && _loaded) ...[
                                  const SizedBox(height: 16),
                                  Row(
                                    children: [
                                      for (var i = 0; i < 3; i++) ...[
                                        if (i > 0) const SizedBox(width: 8),
                                        Expanded(
                                          child: _Counter(
                                            value: counts[i],
                                            label: [
                                              'Menunggu',
                                              'Diproses',
                                              'Siap',
                                            ][i],
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              for (final filter in _Filter.values)
                                ChoiceChip(
                                  label: Text(filter.label),
                                  selected: filter == _filter,
                                  onSelected: (_) => _select(filter),
                                  selectedColor: AppTheme.softBlush,
                                ),
                            ],
                          ),
                          if (_loading) ...[
                            const SizedBox(height: 10),
                            const LinearProgressIndicator(),
                          ],
                          if (_failed) ...[
                            const SizedBox(height: 10),
                            Text(
                              _loaded
                                  ? 'Data terakhir. Gagal memperbarui pesanan.'
                                  : 'Gagal memuat pesanan. Periksa koneksi dan akses.',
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
                    if (orders.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.all(24),
                        child: Center(
                          child: Text(
                            _loading
                                ? 'Memuat pesanan...'
                                : _failed && !_loaded
                                ? 'Belum dapat menampilkan pesanan.'
                                : 'Tidak ada pesanan pada kategori ini.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      );
                    }
                    final order = orders[index - 1];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _OrderCard(
                        order: order,
                        onTap: () => _open(order),
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }
}

class _Counter extends StatelessWidget {
  const _Counter({required this.value, required this.label});
  final int value;
  final String label;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      children: [
        Text(
          '$value',
          style: AppTypography.sectionTitle.copyWith(color: Colors.white),
        ),
        Text(
          label,
          textAlign: TextAlign.center,
          style: AppTypography.caption.copyWith(color: Colors.white),
        ),
      ],
    ),
  );
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge(this.order);
  final SellerOrder order;
  @override
  Widget build(BuildContext context) {
    final color = _statusColor(order);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        order.pendingRefund ? 'Menunggu refund' : order.status.label,
        style: AppTypography.caption.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.onTap});
  final SellerOrder order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppDecoratedCard(
    showBorder: true,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('#${order.shortId}', style: AppTypography.cardTitle),
              _StatusBadge(order),
            ],
          ),
          const SizedBox(height: 10),
          Text(order.kantinName, style: AppTypography.cardTitle),
          const SizedBox(height: 4),
          Text(
            'Target: ${SellerOrder.wib(order.pickup)}',
            style: AppTypography.caption,
          ),
          const SizedBox(height: 4),
          Text(
            '${order.methodLabel} • ${order.paymentLabel}',
            style: AppTypography.caption,
          ),
          const Divider(height: 24),
          Row(
            children: [
              Expanded(
                child: Text(
                  MenuModel.rupiah(order.total),
                  style: AppTypography.price.copyWith(color: AppTheme.primary),
                ),
              ),
              const Text('Detail', style: AppTypography.caption),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppTheme.primary,
                size: 20,
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class SellerOrderDetailPage extends StatefulWidget {
  const SellerOrderDetailPage({
    super.key,
    required this.owner,
    required this.order,
  });
  final String owner;
  final SellerOrder order;
  @override
  State<SellerOrderDetailPage> createState() => _SellerOrderDetailPageState();
}

class _SellerOrderDetailPageState extends State<SellerOrderDetailPage>
    with WidgetsBindingObserver {
  SellerOrderDetail? _detail;
  bool _loading = true, _failed = false, _busy = false;
  int _generation = 0;
  StreamSubscription<dynamic>? _auth;
  Timer? _timer;
  bool get _sameUser => AuthService.currentUser?.id == widget.owner;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _auth = AuthService.authStateChanges.listen((_) {
      if (mounted && !_sameUser) {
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
          !_loading &&
          !_busy &&
          _sameUser &&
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
        !_busy &&
        !_loading &&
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
    if (!mounted || !_sameUser) {
      return;
    }
    final request = ++_generation;
    setState(() => _loading = true);
    try {
      final result = await SellerOrderService.detail(
        widget.owner,
        widget.order.id,
        widget.order.kantinId,
      ).timeout(const Duration(seconds: 25));
      if (mounted && _sameUser && request == _generation) {
        setState(() {
          _detail = result;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted && _sameUser && request == _generation) {
        setState(() {
          _detail = null; // Do not retain potentially revoked buyer phone.
          _failed = true;
        });
      }
    } finally {
      if (mounted && request == _generation) {
        setState(() => _loading = false);
      }
    }
  }

  String _label(SellerOrderAction action, SellerOrder order) =>
      switch (action) {
        SellerOrderAction.accept => 'Terima pesanan',
        SellerOrderAction.ready => 'Tandai siap diambil',
        SellerOrderAction.pay => 'Konfirmasi pembayaran',
        SellerOrderAction.finish => 'Selesaikan pesanan',
        SellerOrderAction.cancel =>
          order.status == SellerOrderStatus.waiting
              ? 'Tolak pesanan'
              : 'Batalkan pesanan',
        SellerOrderAction.refund => 'Konfirmasi refund',
      };

  String _description(
    SellerOrderAction action,
    SellerOrder order,
  ) => switch (action) {
    SellerOrderAction.accept =>
      'Pastikan kantin dapat menyiapkan seluruh menu pesanan ini.',
    SellerOrderAction.ready =>
      'Pembeli boleh langsung mengambil pesanan tanpa menunggu jam target.',
    SellerOrderAction.pay =>
      'Pastikan dana ${MenuModel.rupiah(order.total)} melalui ${order.methodLabel.toLowerCase()} benar-benar sudah diterima. Ini bukan pemrosesan pembayaran otomatis.',
    SellerOrderAction.finish =>
      'Pastikan pembayaran lunas dan pesanan sudah diserahkan kepada pembeli.',
    SellerOrderAction.cancel =>
      order.payment == 'lunas'
          ? 'Pesanan dibatalkan. Pembayaran yang sudah diterima perlu dikembalikan secara manual.'
          : 'Masukkan alasan yang jelas agar pembeli mengetahui penyebab pembatalan.',
    SellerOrderAction.refund =>
      'Pastikan seluruh dana ${MenuModel.rupiah(order.total)} benar-benar sudah dikembalikan kepada pembeli secara manual.',
  };

  Future<void> _act(SellerOrderAction action, SellerOrder order) async {
    if (_busy || _loading || _failed || !_sameUser) {
      return;
    }
    setState(() => _busy = true);
    try {
      final reason = await showDialog<String>(
        context: context,
        builder: (_) => _ActionDialog(
          title: _label(action, order),
          description: _description(action, order),
          cancelOrder: action == SellerOrderAction.cancel,
        ),
      );
      if (!mounted || !_sameUser || reason == null) {
        return;
      }
      await SellerOrderService.act(
        widget.owner,
        order,
        action,
        reason: reason,
      ).timeout(const Duration(seconds: 25));
      if (mounted && _sameUser) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Perubahan pesanan berhasil.')),
        );
      }
    } on PostgrestException catch (error) {
      if (mounted && _sameUser) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error.code == 'P0001'
                  ? error.message
                  : 'Perubahan belum terkonfirmasi. Periksa status terbaru.',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted && _sameUser) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Perubahan belum terkonfirmasi. Muat ulang untuk memastikan.',
            ),
          ),
        );
      }
    } finally {
      if (mounted && _sameUser) {
        await _load();
        if (mounted && _sameUser) {
          setState(() => _busy = false);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _sameUser ? _detail : null;
    final order = data?.order;
    final disabled = _busy || _loading || _failed;
    return Scaffold(
      appBar: AppHeader(title: const Text('Detail Pesanan')),
      body: SellerMenuBackground(
        child: RefreshIndicator(
          onRefresh: _busy ? () async {} : _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              if (_loading || _busy) const LinearProgressIndicator(),
              if (data == null || order == null) ...[
                const SizedBox(height: 20),
                Text(
                  !_sameUser
                      ? 'Sesi pengguna berubah.'
                      : _failed
                      ? 'Gagal memuat detail pesanan.'
                      : 'Memuat detail pesanan...',
                ),
                if (_failed && _sameUser)
                  TextButton.icon(
                    onPressed: _loading ? null : _load,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Coba lagi'),
                  ),
              ] else ...[
                AppDecoratedCard(
                  variant: AppCardVariant.maroon,
                  showAbstract: true,
                  overlayColor: Colors.white,
                  overlayOpacity: 0.17,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '#${order.shortId}',
                        style: AppTypography.caption.copyWith(
                          color: Colors.white70,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        order.status.label,
                        style: AppTypography.sectionTitle.copyWith(
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        order.kantinName,
                        style: AppTypography.cardTitle.copyWith(
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Target ambil: ${SellerOrder.wib(order.pickup)}',
                        style: AppTypography.caption.copyWith(
                          color: Colors.white,
                        ),
                      ),
                      if (order.status == SellerOrderStatus.ready) ...[
                        const SizedBox(height: 8),
                        const Text(
                          'Pembeli boleh langsung mengambil pesanan.',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _section('Informasi pembeli', [
                  if (data.buyer == null)
                    Text(
                      data.buyerFailed
                          ? 'Profil belum dapat dimuat. Perbarui detail.'
                          : 'Profil pembeli tidak tersedia.',
                    ),
                  if (data.buyer case final buyer?) ...[
                    _info('Nama', buyer.name ?? '—'),
                    if (buyer.username != null)
                      _info('Username', buyer.username!),
                    if (buyer.identity != null)
                      _info('Identitas', buyer.identity!),
                    if (!_loading && buyer.phone != null) ...[
                      const SizedBox(height: 4),
                      const Text('Nomor HP', style: AppTypography.caption),
                      SelectableText(buyer.phone!, style: AppTypography.body),
                    ],
                  ],
                ]),
                const SizedBox(height: 12),
                _section('Rincian pesanan', [
                  if (data.items.isEmpty)
                    const Text('Item pesanan tidak tersedia.'),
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
                        Text(
                          MenuModel.rupiah(item.subtotal),
                          style: AppTypography.body,
                        ),
                      ],
                    ),
                    const Divider(height: 18),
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
                          style: AppTypography.price,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _info(
                    'Pembayaran',
                    '${order.methodLabel} • ${order.paymentLabel}',
                  ),
                ]),
                const SizedBox(height: 12),
                if (order.note?.trim().isNotEmpty == true) ...[
                  _section('Catatan pembeli', [
                    Text(order.note!, style: AppTypography.body),
                  ]),
                  const SizedBox(height: 12),
                ],
                _section('Riwayat aktivitas', [
                  _info('Dipesan', SellerOrder.wib(order.created)),
                  if (order.processed != null)
                    _info('Diterima', SellerOrder.wib(order.processed)),
                  if (order.readyAt != null)
                    _info('Siap diambil', SellerOrder.wib(order.readyAt)),
                  if (order.paid != null)
                    _info('Pembayaran diterima', SellerOrder.wib(order.paid)),
                  if (order.completed != null)
                    _info('Selesai', SellerOrder.wib(order.completed)),
                  if (order.cancelled != null)
                    _info('Dibatalkan', SellerOrder.wib(order.cancelled)),
                  if (order.reason?.trim().isNotEmpty == true)
                    _info('Alasan', order.reason!),
                  if (order.refunded != null)
                    _info(
                      'Refund dikonfirmasi',
                      SellerOrder.wib(order.refunded),
                    ),
                ]),
                const SizedBox(height: 12),
                if (order.status == SellerOrderStatus.cancelled &&
                    order.payment == 'lunas')
                  const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: Text(
                      'Pembayaran masih tercatat lunas setelah pembatalan. '
                      'Hubungi admin untuk memeriksa kewajiban pengembalian dana.',
                    ),
                  ),
                if (!data.scope.canManage)
                  const Text(
                    'Kantin telah diarsipkan. Pesanan hanya dapat dilihat.',
                  ),
                if (data.scope.canManage &&
                    data.items.isEmpty &&
                    order.status.active)
                  const Text(
                    'Rincian menu belum tersedia. Muat ulang sebelum mengelola pesanan.',
                  ),
                for (final action in order.actions(
                  canManage: data.scope.canManage,
                )) ...[
                  if (action == SellerOrderAction.cancel)
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.error,
                      ),
                      onPressed: disabled ? null : () => _act(action, order),
                      child: Text(_label(action, order)),
                    )
                  else
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                      ),
                      onPressed:
                          disabled ||
                              (data.items.isEmpty && order.status.active)
                          ? null
                          : () => _act(action, order),
                      child: Text(_label(action, order)),
                    ),
                  const SizedBox(height: 6),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _section(String title, List<Widget> items) => AppDecoratedCard(
    showBorder: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: AppTypography.sectionTitle),
        const SizedBox(height: 12),
        ...items,
      ],
    ),
  );

  Widget _info(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTypography.caption),
        Text(value, style: AppTypography.body),
      ],
    ),
  );
}

class _ActionDialog extends StatefulWidget {
  const _ActionDialog({
    required this.title,
    required this.description,
    required this.cancelOrder,
  });
  final String title, description;
  final bool cancelOrder;
  @override
  State<_ActionDialog> createState() => _ActionDialogState();
}

class _ActionDialogState extends State<_ActionDialog> {
  String _reason = '';
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(widget.description),
          if (widget.cancelOrder) ...[
            const SizedBox(height: 12),
            TextField(
              maxLength: 500,
              minLines: 2,
              maxLines: 4,
              onChanged: (value) => setState(() => _reason = value),
              decoration: const InputDecoration(
                labelText: 'Alasan wajib diisi',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Kembali'),
      ),
      FilledButton(
        onPressed: widget.cancelOrder && _reason.trim().isEmpty
            ? null
            : () => Navigator.pop(context, _reason.trim()),
        child: const Text('Konfirmasi'),
      ),
    ],
  );
}
