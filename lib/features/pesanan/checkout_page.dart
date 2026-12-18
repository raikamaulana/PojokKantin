import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/app_gradients.dart';
import '../../core/app_typography.dart';
import '../../core/models/cart_model.dart';
import '../../core/models/checkout_attempt.dart';
import '../../core/models/image_config.dart';
import '../../core/models/menu_model.dart';
import '../../core/models/order_draft.dart';
import '../../core/models/pickup_window.dart';
import '../../core/route_names.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/cart_service.dart';
import '../../core/services/order_service.dart';
import '../../core/theme.dart';
import '../../shared/app_decorated_card.dart';
import '../../shared/app_error_state.dart';
import '../../shared/app_header.dart';
import '../../shared/app_loading.dart';
import '../../shared/app_network_image.dart';
import '../menu/catalog_background.dart';

class CheckoutPage extends StatefulWidget {
  const CheckoutPage({super.key});

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  final _owner = AuthService.currentUser?.id;
  final _note = TextEditingController();
  String? _kantinId;
  OrderDraft? _draft;
  CheckoutAttempt? _pending;
  CheckoutPayment? _payment;
  DateTime? _pickup;
  String? _orderId, _error, _notice;
  bool _initialized = false, _loading = true, _submitting = false;
  StreamSubscription<dynamic>? _auth;

  bool get _same => _owner != null && AuthService.currentUser?.id == _owner;

  @override
  void initState() {
    super.initState();
    _auth = AuthService.authStateChanges.listen((_) {
      if (mounted && !_same) {
        setState(() {
          _draft = null;
          _pending = null;
          _orderId = null;
          _loading = false;
          _error = 'Sesi pengguna berubah.';
        });
      }
    }, onError: (Object _) {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) {
      return;
    }
    _initialized = true;
    final argument = ModalRoute.of(context)?.settings.arguments;
    if (!_same || argument is! String || argument.trim().isEmpty) {
      _loading = false;
      _error = 'Pilih kantin dari halaman keranjang untuk checkout.';
      return;
    }
    _kantinId = argument;
    unawaited(_load());
  }

  @override
  void dispose() {
    _auth?.cancel();
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted || !_same || _kantinId == null) {
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _draft = null;
      _pending = null;
    });
    try {
      final pending = await CartService.pending(_owner!, _kantinId!);
      if (!mounted || !_same) {
        return;
      }
      if (pending != null) {
        setState(() => _pending = pending);
        return;
      }
      final draft = await OrderService.prepareCheckout(_owner, _kantinId!);
      if (mounted && _same) {
        setState(() => _draft = draft);
      }
    } on CartException catch (e) {
      if (mounted && _same) {
        setState(() => _error = e.message);
      }
    } catch (_) {
      if (mounted && _same) {
        setState(() => _error = 'Gagal memeriksa pesanan. Coba lagi.');
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  String _timeText(DateTime utc) {
    final wib = utc.toUtc().add(const Duration(hours: 7));
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(wib.day)}/${two(wib.month)}/${wib.year} • ${two(wib.hour)}:${two(wib.minute)} WIB';
  }

  PickupWindow _window(OrderDraft draft) {
    final kantin = draft.lines.first.current?.kantin;
    return PickupWindow.forHours(
      now: DateTime.now(),
      opens: kantin?.jamBuka,
      closes: kantin?.jamTutup,
    );
  }

  Future<void> _choosePickup() async {
    final draft = _draft;
    if (draft == null) {
      return;
    }
    PickupWindow window;
    try {
      window = _window(draft);
    } on CartException catch (e) {
      setState(() => _notice = e.message);
      return;
    }
    final choices = window.choices;
    if (choices.isEmpty) {
      setState(
        () => _notice =
            'Tidak ada waktu pengambilan yang memenuhi minimal 15 menit. Pilih kantin lain atau coba nanti.',
      );
      return;
    }
    final selected = await showModalBottomSheet<DateTime>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: FractionallySizedBox(
          heightFactor: 0.65,
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Pilih jam pengambilan (WIB)',
                  style: AppTypography.sectionTitle,
                ),
              ),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  itemCount: choices.length,
                  separatorBuilder: (_, index) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final choice = choices[index];
                    return ListTile(
                      selected: choice == _pickup,
                      leading: const Icon(
                        Icons.schedule_rounded,
                        color: AppTheme.primary,
                      ),
                      title: Text(_timeText(choice), style: AppTypography.body),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.pop(sheetContext, choice),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || !_same || selected == null) {
      return;
    }
    try {
      if (!_window(draft).contains(selected)) {
        throw const CartException(
          'Jam pengambilan sudah tidak berlaku. Pilih ulang.',
        );
      }
      setState(() {
        _pickup = selected;
        _notice = null;
      });
    } on CartException catch (e) {
      setState(() => _notice = e.message);
    }
  }

  String _pickupHint(OrderDraft draft) {
    try {
      final window = _window(draft);
      return window.outsideHours
          ? 'Kantin buka di luar jam operasional. Pengambilan 15–30 menit dari sekarang, tetap hari ini.'
          : 'Minimal 15 menit dari sekarang, paling lambat ${_timeText(window.maximum)}.';
    } on CartException catch (e) {
      return e.message;
    }
  }

  Future<void> _submit() async {
    if (_submitting || !_same) {
      return;
    }
    final pending = _pending;
    final draft = _draft;
    final pickup = _pickup;
    final payment = _payment;
    if (pending == null &&
        (draft == null ||
            pickup == null ||
            !pickup.isAfter(DateTime.now()) ||
            payment == null)) {
      setState(
        () => _notice =
            'Pilih jam pengambilan yang masih berlaku dan metode pembayaran.',
      );
      return;
    }
    setState(() {
      _submitting = true;
      _notice = null;
    });
    try {
      final String orderId;
      if (pending != null) {
        orderId = await OrderService.retry(_owner!, pending.kantinId);
      } else {
        if (draft == null || pickup == null || payment == null) {
          throw const CartException('Lengkapi checkout terlebih dahulu.');
        }
        orderId = await OrderService.submit(
          owner: _owner!,
          draft: draft,
          pickup: pickup,
          payment: payment,
          note: _note.text,
        );
      }
      if (mounted && _same) {
        setState(() {
          _orderId = orderId;
          _pending = null;
          _draft = null;
        });
      }
    } on CheckoutConfirmedException catch (e) {
      if (mounted && _same) {
        setState(() {
          _orderId = e.orderId;
          _notice = e.message;
          _pending = null;
          _draft = null;
        });
      }
    } on CartException catch (e) {
      if (mounted && _same) {
        setState(() => _notice = e.message);
        await _load();
      }
    } catch (_) {
      if (mounted && _same) {
        setState(
          () => _notice =
              'Gagal memproses checkout. Periksa status sebelum mencoba lagi.',
        );
        await _load();
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pending = _same ? _pending : null;
    final draft = _same ? _draft : null;
    final orderId = _same ? _orderId : null;
    final canSubmit =
        !_loading &&
        !_submitting &&
        _same &&
        (pending != null ||
            (draft != null && _pickup != null && _payment != null));
    return PopScope(
      canPop: !_submitting,
      child: Scaffold(
        appBar: AppHeader(title: const Text('Checkout')),
        body: CatalogBackground(
          child: _loading
              ? const AppLoading(message: 'Memeriksa pesanan...')
              : orderId != null
              ? _success(orderId)
              : _content(draft, pending),
        ),
        bottomNavigationBar:
            orderId != null || (draft == null && pending == null)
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
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Total pesanan',
                              style: AppTypography.cardTitle,
                            ),
                          ),
                          Text(
                            MenuModel.rupiah(
                              pending?.expectedTotal ??
                                  draft?.estimatedTotal ??
                                  0,
                            ),
                            style: AppTypography.price.copyWith(
                              color: AppTheme.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ElevatedButton.icon(
                        onPressed: canSubmit ? _submit : null,
                        icon: _submitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.receipt_long_outlined),
                        label: Text(
                          _submitting
                              ? 'Memproses...'
                              : pending != null
                              ? 'Periksa / Coba Lagi'
                              : 'Buat Pesanan',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _content(OrderDraft? draft, CheckoutAttempt? pending) {
    if (draft == null && pending == null) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (_notice != null) ...[
            _noticeCard(_notice!),
            const SizedBox(height: 12),
          ],
          AppErrorState(
            message: _error ?? 'Pesanan belum siap.',
            onRetry: _same && _kantinId != null && !_submitting ? _load : null,
          ),
          TextButton(
            onPressed: () => Navigator.maybePop(context),
            child: const Text('Kembali ke Keranjang'),
          ),
        ],
      );
    }
    final entries =
        pending?.entries ??
        draft?.lines.map((line) => line.saved).toList() ??
        const <CartEntry>[];
    final kantin = draft?.lines.first.current?.kantin;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        AppDecoratedCard(
          variant: AppCardVariant.maroon,
          showAbstract: true,
          overlayColor: Colors.white,
          overlayOpacity: 0.17,
          child: Row(
            children: [
              const Icon(
                Icons.storefront_outlined,
                color: Colors.white,
                size: 32,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      kantin?.nama ?? entries.first.kantinName,
                      style: AppTypography.sectionTitle.copyWith(
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      kantin?.lokasi ?? 'Ringkasan transaksi',
                      style: AppTypography.caption.copyWith(
                        color: Colors.white70,
                      ),
                    ),
                    if (kantin != null)
                      Text(
                        '${kantin.jamOperasional} WIB',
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
        const SizedBox(height: 16),
        const Text('Menu pesanan', style: AppTypography.sectionTitle),
        const SizedBox(height: 8),
        AppDecoratedCard(
          showBorder: true,
          child: Column(
            children: [
              for (final entry in entries) ...[
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: AppNetworkImage(
                        path: entry.imageUrl,
                        type: AppImageType.menu,
                        width: 54,
                        height: 54,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(entry.nama, style: AppTypography.cardTitle),
                          Text(
                            '${entry.jumlah} × ${MenuModel.rupiah(entry.harga)}',
                            style: AppTypography.caption,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      MenuModel.rupiah(entry.harga * entry.jumlah),
                      style: AppTypography.cardTitle,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (pending != null) ...[
          _noticeCard(
            'Checkout tertunda. Jam, metode, menu, serta catatan dikunci agar percobaan ulang tidak membuat pesanan ganda.',
          ),
          const SizedBox(height: 12),
          AppDecoratedCard(
            showBorder: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Jam pengambilan', style: AppTypography.cardTitle),
                Text(_timeText(pending.pickup), style: AppTypography.body),
                const Divider(),
                const Text('Metode pembayaran', style: AppTypography.cardTitle),
                Text(pending.payment.label, style: AppTypography.body),
                const Divider(),
                const Text('Catatan pesanan', style: AppTypography.cardTitle),
                Text(
                  pending.note.isEmpty ? 'Tidak ada catatan' : pending.note,
                  style: AppTypography.body,
                ),
              ],
            ),
          ),
        ] else if (draft != null) ...[
          const Text('Jam pengambilan', style: AppTypography.sectionTitle),
          const SizedBox(height: 8),
          AppDecoratedCard(
            variant: AppCardVariant.blush,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OutlinedButton.icon(
                  onPressed: _submitting ? null : _choosePickup,
                  icon: const Icon(Icons.schedule_rounded),
                  label: Text(
                    _pickup == null
                        ? 'Pilih jam hari ini (WIB)'
                        : _timeText(_pickup!),
                  ),
                ),
                const SizedBox(height: 8),
                Text(_pickupHint(draft), style: AppTypography.caption),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Catatan pesanan (opsional)',
            style: AppTypography.sectionTitle,
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _note,
            enabled: !_submitting,
            maxLength: 500,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              hintText: 'Contoh: Makan ditempat/dibungkus, sambelnya lebihin, pedes sedang, dll.',
              filled: true,
              fillColor: Colors.white,
            ),
          ),
          const SizedBox(height: 12),
          const Text('Metode pembayaran', style: AppTypography.sectionTitle),
          const SizedBox(height: 8),
          _paymentOption(
            CheckoutPayment.cash,
            Icons.payments_outlined,
            'Bayar tunai saat mengambil pesanan.',
          ),
          const SizedBox(height: 8),
          _paymentOption(
            CheckoutPayment.transfer,
            Icons.account_balance_outlined,
            'Transfer sesuai arahan kantin saat pengambilan.',
          ),
          const SizedBox(height: 12),
          const AppDecoratedCard(
            variant: AppCardVariant.cream,
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded, color: AppTheme.primary),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Pembayaran diperiksa dan dikonfirmasi langsung oleh penjual saat pesanan siap diambil. Tidak ada pembayaran otomatis di aplikasi.',
                    style: AppTypography.caption,
                  ),
                ),
              ],
            ),
          ),
        ],
        if (_notice != null) ...[
          const SizedBox(height: 12),
          _noticeCard(_notice!),
        ],
      ],
    );
  }

  Widget _paymentOption(
    CheckoutPayment payment,
    IconData icon,
    String description,
  ) {
    final selected = _payment == payment;
    return AppDecoratedCard(
      variant: selected ? AppCardVariant.blush : AppCardVariant.white,
      showBorder: true,
      onTap: _submitting
          ? null
          : () => setState(() {
              _payment = payment;
              _notice = null;
            }),
      child: Row(
        children: [
          Icon(icon, color: AppTheme.primary, size: 25),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(payment.label, style: AppTypography.cardTitle),
                const SizedBox(height: 4),
                Text(description, style: AppTypography.caption),
              ],
            ),
          ),
          Icon(
            selected ? Icons.radio_button_checked : Icons.radio_button_off,
            color: AppTheme.primary,
          ),
        ],
      ),
    );
  }

  Widget _noticeCard(String text) => AppDecoratedCard(
    variant: AppCardVariant.blush,
    child: Text(
      text,
      style: AppTypography.description.copyWith(color: AppTheme.error),
    ),
  );

  Widget _success(String orderId) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      AppDecoratedCard(
        variant: AppCardVariant.maroon,
        showAbstract: true,
        overlayColor: Colors.white,
        overlayOpacity: 0.17,
        child: Column(
          children: [
            const Icon(
              Icons.check_circle_outline_rounded,
              color: Colors.white,
              size: 60,
            ),
            const SizedBox(height: 12),
            Text(
              'Pesanan berhasil dibuat!',
              textAlign: TextAlign.center,
              style: AppTypography.pageTitle.copyWith(color: Colors.white),
            ),
            const SizedBox(height: 8),
            Text(
              'Pesanan sudah tercatat di sistem. Pembayaran dikonfirmasi langsung oleh penjual.',
              textAlign: TextAlign.center,
              style: AppTypography.description.copyWith(color: Colors.white),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      AppDecoratedCard(
        showBorder: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('ID Pesanan', style: AppTypography.cardTitle),
            const SizedBox(height: 8),
            SelectableText(orderId, style: AppTypography.caption),
          ],
        ),
      ),
      if (_notice != null) ...[
        const SizedBox(height: 12),
        _noticeCard(_notice!),
      ],
      const SizedBox(height: 16),
      ElevatedButton(
        onPressed: _submitting
            ? null
            : () => Navigator.pushNamed(
                context,
                AppRoutes.pesananDetail,
                arguments: orderId,
              ),
        child: const Text('Pantau Pesanan'),
      ),
      const SizedBox(height: 8),
      OutlinedButton(
        onPressed: _submitting ? null : () => Navigator.maybePop(context),
        child: const Text('Kembali ke Keranjang'),
      ),
    ],
  );
}
