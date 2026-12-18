import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/app_gradients.dart';
import '../../core/app_typography.dart';
import '../../core/models/cart_model.dart';
import '../../core/models/menu_model.dart';
import '../../core/models/image_config.dart';
import '../../core/models/order_draft.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/order_service.dart';
import '../../core/theme.dart';
import '../../shared/app_decorated_card.dart';
import '../../shared/app_error_state.dart';
import '../../shared/app_header.dart';
import '../../shared/app_loading.dart';
import '../../shared/app_network_image.dart';
import '../menu/catalog_background.dart';

/// Read-only order review until create_order is integrated in Phase 8.3.
class CheckoutPage extends StatefulWidget {
  const CheckoutPage({super.key});

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  final _owner = AuthService.currentUser?.id;
  OrderDraft? _draft;
  String? _kantinId;
  bool _initialized = false;
  bool _loading = true;
  String? _error;
  StreamSubscription<dynamic>? _auth;

  bool get _same => _owner != null && AuthService.currentUser?.id == _owner;

  @override
  void initState() {
    super.initState();
    _auth = AuthService.authStateChanges.listen((_) {
      if (mounted && !_same) {
        setState(() {
          _draft = null;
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
    if (!_same) {
      _loading = false;
      _error = 'Sesi pengguna berubah.';
    } else if (argument is String && argument.trim().isNotEmpty) {
      _kantinId = argument;
      unawaited(_load());
    } else {
      _loading = false;
      _error = 'Pilih kantin dari halaman keranjang untuk checkout.';
    }
  }

  @override
  void dispose() {
    _auth?.cancel();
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
    });
    try {
      final draft = await OrderService.prepareCheckout(_owner!, _kantinId!);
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

  @override
  Widget build(BuildContext context) {
    final draft = _same ? _draft : null;
    return Scaffold(
      appBar: AppHeader(title: const Text('Checkout')),
      body: CatalogBackground(
        child: _loading
            ? const AppLoading(message: 'Memeriksa pesanan...')
            : draft == null
            ? ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  AppErrorState(
                    message: _error ?? 'Pesanan belum siap.',
                    onRetry: _same && _kantinId != null ? _load : null,
                  ),
                  TextButton(
                    onPressed: () => Navigator.maybePop(context),
                    child: const Text('Kembali ke Keranjang'),
                  ),
                ],
              )
            : ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  AppDecoratedCard(
                    variant: AppCardVariant.blush,
                    showPattern: true,
                    overlayOpacity: 0.06,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          draft.lines.first.current?.kantin.nama ??
                              draft.lines.first.saved.kantinName,
                          style: AppTypography.sectionTitle,
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Ringkasan pesanan kantin ini',
                          style: AppTypography.description,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  AppDecoratedCard(
                    showBorder: true,
                    child: Column(
                      children: [
                        for (final line in draft.lines) ...[
                          Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: AppNetworkImage(
                                  path:
                                      line.current?.menu.imageUrl ??
                                      line.saved.imageUrl,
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
                                    Text(
                                      line.current?.menu.nama ??
                                          line.saved.nama,
                                      style: AppTypography.cardTitle,
                                    ),
                                    Text(
                                      '${line.saved.jumlah} × ${MenuModel.rupiah(line.unitPrice)}',
                                      style: AppTypography.caption,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                MenuModel.rupiah(line.subtotal),
                                style: AppTypography.cardTitle,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                        ],
                        const Divider(),
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Estimasi total',
                                style: AppTypography.cardTitle,
                              ),
                            ),
                            Text(
                              MenuModel.rupiah(draft.estimatedTotal),
                              style: AppTypography.price.copyWith(
                                color: AppTheme.accent,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const AppDecoratedCard(
                    variant: AppCardVariant.cream,
                    child: Text(
                      'Pemesanan belum dapat dikirim. Belum ada transaksi atau pembayaran yang dibuat.',
                      style: AppTypography.description,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const ElevatedButton(
                    onPressed: null,
                    child: Text('Buat Pesanan'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: () => Navigator.maybePop(context),
                    child: const Text('Kembali ke Keranjang'),
                  ),
                ],
              ),
      ),
    );
  }
}
