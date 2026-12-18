import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/cart_model.dart';
import '../models/checkout_attempt.dart';
import '../models/order_draft.dart';
import '../models/pickup_window.dart';
import 'auth_service.dart';
import 'cart_service.dart';
import 'supabase_service.dart';

class CheckoutPendingException extends CartException {
  const CheckoutPendingException(super.message);
}

class CheckoutConfirmedException extends CartException {
  const CheckoutConfirmedException(this.orderId, super.message);
  final String orderId;
}

class OrderService {
  OrderService._();

  static final _active = <String>{};

  static void _check(String owner) {
    if (AuthService.currentUser?.id != owner) {
      throw const CartException('Sesi pengguna berubah.');
    }
  }

  static Future<OrderDraft> prepareCheckout(
    String owner,
    String kantinId,
  ) async {
    if (kantinId.trim().isEmpty) {
      throw const CartException('Pilih kantin yang ingin di-checkout.');
    }
    final review = await CartService.review(owner, kantinId: kantinId);
    return OrderDraft.fromReview(review, kantinId);
  }

  static Future<String> submit({
    required String owner,
    required OrderDraft draft,
    required DateTime pickup,
    required CheckoutPayment payment,
    String note = '',
  }) async {
    _check(owner);
    if (draft.buyerId != owner || !pickup.isAfter(DateTime.now())) {
      throw const CartException('Pilih jam pengambilan yang masih berlaku.');
    }
    final key = '$owner:${draft.kantinId}';
    if (!_active.add(key)) {
      throw const CheckoutPendingException('Checkout masih berlangsung.');
    }
    try {
      final attempt = CheckoutAttempt(
        requestId: CheckoutAttempt.newRequestId(),
        kantinId: draft.kantinId,
        entries: draft.lines.map((line) => line.saved),
        pickup: pickup,
        payment: payment,
        expectedTotal: draft.estimatedTotal,
        note: note,
      );
      // Recheck catalogue and unit prices before freezing the request.
      final latest = await CartService.review(owner, kantinId: draft.kantinId);
      final liveDraft = OrderDraft.fromReview(latest, draft.kantinId);
      if (!attempt.matches(latest.cart) ||
          liveDraft.estimatedTotal != attempt.expectedTotal) {
        throw const CartException(
          'Keranjang atau harga berubah. Periksa kembali sebelum checkout.',
        );
      }
      final kantin = liveDraft.lines.first.current?.kantin;
      final window = PickupWindow.forHours(
        now: DateTime.now(),
        opens: kantin?.jamBuka,
        closes: kantin?.jamTutup,
      );
      if (!window.contains(pickup)) {
        throw const CartException(
          'Jam pengambilan sudah tidak sesuai batas kantin. Pilih ulang.',
        );
      }
      // Persist immutable request before contacting Supabase. Also checks that
      // the current local group still matches what the buyer approved.
      await CartService.beginCheckout(owner, attempt);
      return await _send(owner, attempt, fresh: true);
    } finally {
      _active.remove(key);
    }
  }

  static Future<String> retry(String owner, String kantinId) async {
    _check(owner);
    final key = '$owner:$kantinId';
    if (!_active.add(key)) {
      throw const CheckoutPendingException('Checkout masih berlangsung.');
    }
    try {
      final attempt = await CartService.pending(owner, kantinId);
      if (attempt == null) {
        throw const CartException(
          'Tidak ada checkout tertunda. Muat ulang keranjang.',
        );
      }
      // Do not revalidate current price/time/open state before retry. The RPC
      // returns an existing order first, even if the catalogue has changed.
      return await _send(owner, attempt, fresh: false);
    } finally {
      _active.remove(key);
    }
  }

  // These audited business errors occur only after the public RPC's
  // existing-request lookup. They prove an unresolved attempt did not commit.
  static const _afterLookup = {
    'Kantin tidak ditemukan.',
    'Kantin belum dapat menerima pesanan karena profil pemilik tidak memenuhi persyaratan.',
    'Kantin tidak tersedia.',
    'Kantin sedang tutup.',
    'Anda tidak dapat memesan dari kantin sendiri.',
    'Lokasi kantin tidak aktif.',
    'Jam operasional kantin tidak valid.',
    'Waktu pengambilan wajib diisi dan harus valid.',
    'Waktu pengambilan harus setelah waktu sekarang.',
    'Pengambilan pesanan harus pada hari yang sama.',
    'Waktu pengambilan tidak boleh melewati jam tutup kantin.',
    'Kantin buka di luar jam operasional. Pengambilan maksimal 30 menit dari sekarang.',
    'Waktu pengambilan minimal 15 menit dari sekarang.',
    'Kantin buka di luar jam operasional. Pengambilan minimal 10 menit dari sekarang.',
    'Kantin buka di luar jam operasional. Pengambilan maksimal 15 menit dari sekarang.',
    'Kantin buka di luar jam operasional. Pengambilan maksimal 10 menit dari sekarang.',
    'Menu tidak ditemukan.',
    'Satu pesanan hanya boleh berasal dari satu kantin.',
    'Total pesanan melebihi batas yang diizinkan.',
    'Harga pesanan telah berubah. Silakan periksa kembali keranjang.',
  };

  static bool _definitelyRejectedOnRetry(String message) =>
      _afterLookup.contains(message) ||
      (message.startsWith('Menu ') &&
          (message.endsWith(' sudah tidak dijual.') ||
              message.endsWith(' sedang habis.')));

  static Future<String> _send(
    String owner,
    CheckoutAttempt attempt, {
    required bool fresh,
  }) async {
    String orderId;
    try {
      _check(owner);
      final response = await SupabaseService.client
          .rpc('create_order_with_note', params: attempt.rpcParams)
          .timeout(const Duration(seconds: 40));
      _check(owner);
      if (response is! String ||
          !CheckoutAttempt.uuidPattern.hasMatch(response)) {
        throw const CheckoutPendingException(
          'Respons server belum dapat dipastikan.',
        );
      }
      orderId = response;
    } on PostgrestException catch (e) {
      // PostgreSQL P0001 is an explicit transactional rejection. On a retry,
      // only a rejection AFTER checking for existing request proves no order.
      final conflict =
          e.message ==
          'ID request checkout sudah digunakan untuk transaksi yang berbeda.';
      if (e.code == 'P0001' &&
          !conflict &&
          (fresh || _definitelyRejectedOnRetry(e.message))) {
        try {
          await CartService.resolveCheckout(owner, attempt, success: false);
        } catch (_) {
          throw const CheckoutPendingException(
            'Penolakan diterima, tetapi status lokal belum berhasil disimpan. Periksa ulang.',
          );
        }
        throw CartException(e.message);
      }
      throw const CheckoutPendingException(
        'Hasil checkout belum dapat dipastikan. Periksa koneksi atau sesi, lalu coba lagi dengan request yang sama.',
      );
    } catch (_) {
      throw const CheckoutPendingException(
        'Hasil checkout belum dapat dipastikan. Jangan buat checkout baru; coba lagi dengan request yang sama.',
      );
    }
    try {
      await CartService.resolveCheckout(owner, attempt, success: true);
    } catch (_) {
      throw CheckoutConfirmedException(
        orderId,
        'Pesanan sudah tercatat, tetapi perubahan keranjang belum terkonfirmasi. Jika kantin masih tertunda di keranjang, gunakan Periksa untuk memulihkan pesanan yang sama.',
      );
    }
    return orderId;
  }
}
