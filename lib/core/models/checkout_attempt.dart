import 'dart:math';

import 'cart_model.dart';

enum CheckoutPayment {
  cash('tunai', 'Tunai'),
  transfer('transfer', 'Transfer');

  const CheckoutPayment(this.value, this.label);
  final String value;
  final String label;

  static CheckoutPayment parse(String value) =>
      values.firstWhere((method) => method.value == value);
}

/// The immutable payload sent on every retry, stored before the first RPC.
class CheckoutAttempt {
  CheckoutAttempt({
    required this.requestId,
    required this.kantinId,
    required Iterable<CartEntry> entries,
    required DateTime pickup,
    required this.payment,
    required this.expectedTotal,
    String note = '',
  }) : entries = List.unmodifiable(entries),
       pickup = pickup.toUtc(),
       note = note.trim() {
    if (this.note.length > 500) {
      throw const CartException('Catatan pesanan maksimal 500 karakter.');
    }
    final cart = CartData(this.entries);
    if (!uuidPattern.hasMatch(requestId) ||
        !uuidPattern.hasMatch(kantinId) ||
        cart.entries.isEmpty ||
        cart.entries.length > 100 ||
        cart.entries.any(
          (e) => e.kantinId != kantinId || !uuidPattern.hasMatch(e.menuId),
        ) ||
        expectedTotal <= 0 ||
        expectedTotal > 9999999999 ||
        expectedTotal !=
            cart.entries.fold<int>(0, (sum, e) => sum + e.harga * e.jumlah)) {
      throw const CartException('Data checkout tidak valid.');
    }
  }

  static final uuidPattern = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  final String requestId, kantinId;
  final List<CartEntry> entries;
  final DateTime pickup;
  final CheckoutPayment payment;
  final int expectedTotal;
  final String note;

  static String newRequestId() {
    final random = Random.secure();
    final bytes = List.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  factory CheckoutAttempt.fromJson(Map<String, dynamic> json) =>
      CheckoutAttempt(
        requestId: json['request_id'] as String,
        kantinId: json['kantin_id'] as String,
        entries: (json['entries'] as List).map(
          (e) => CartEntry.fromJson(Map<String, dynamic>.from(e as Map)),
        ),
        pickup: DateTime.parse(json['pickup'] as String),
        payment: CheckoutPayment.parse(json['payment'] as String),
        expectedTotal: json['expected_total'] as int,
        note: (json['note'] as String?) ?? '',
      );

  Map<String, dynamic> toJson() => {
    'request_id': requestId,
    'kantin_id': kantinId,
    'entries': entries.map((e) => e.toJson()).toList(),
    'pickup': pickup.toIso8601String(),
    'payment': payment.value,
    'expected_total': expectedTotal,
    'note': note,
  };

  Map<String, dynamic> get rpcParams => {
    'p_kantin_id': kantinId,
    'p_items': entries
        .map((e) => {'menu_id': e.menuId, 'jumlah': e.jumlah})
        .toList(),
    'p_jam_ambil': pickup.toIso8601String(),
    'p_metode_pembayaran': payment.value,
    'p_checkout_request_id': requestId,
    'p_expected_total': expectedTotal,
    'p_catatan_pesanan': note,
  };

  bool matches(CartData cart) {
    final selected = cart.forKantin(kantinId).entries;
    if (selected.length != entries.length) {
      return false;
    }
    final byId = {for (final e in selected) e.menuId: e};
    return entries.every((e) {
      final actual = byId[e.menuId];
      return actual != null &&
          actual.jumlah == e.jumlah &&
          actual.harga == e.harga;
    });
  }
}

/// One local record contains cart and unresolved attempts together.
class CheckoutCartState {
  CheckoutCartState(this.cart, Iterable<CheckoutAttempt> attempts)
    : pending = Map.unmodifiable({for (final a in attempts) a.kantinId: a}) {
    for (final a in pending.values) {
      if (!a.matches(cart)) {
        throw const CartException(
          'Data checkout tertunda tidak cocok dengan keranjang.',
        );
      }
    }
  }

  final CartData cart;
  final Map<String, CheckoutAttempt> pending;

  factory CheckoutCartState.fromJson(Object? data) {
    // Backwards compatible with the phase 8.2 JSON list.
    final rows = data is List ? data : (data as Map)['entries'] as List;
    final attempts = data is List ? const [] : (data as Map)['pending'] as List;
    return CheckoutCartState(
      CartData(
        rows.map(
          (e) => CartEntry.fromJson(Map<String, dynamic>.from(e as Map)),
        ),
      ),
      attempts.map(
        (e) => CheckoutAttempt.fromJson(Map<String, dynamic>.from(e as Map)),
      ),
    );
  }

  Map<String, dynamic> toJson() => {
    'entries': cart.entries.map((e) => e.toJson()).toList(),
    'pending': pending.values.map((a) => a.toJson()).toList(),
  };

  CheckoutCartState withCart(CartData next) {
    for (final a in pending.values) {
      if (!a.matches(next)) {
        throw const CartException(
          'Selesaikan pengecekan checkout kantin ini terlebih dahulu.',
        );
      }
    }
    return CheckoutCartState(next, pending.values);
  }

  CheckoutCartState begin(CheckoutAttempt attempt) {
    if (pending.containsKey(attempt.kantinId) || !attempt.matches(cart)) {
      throw const CartException(
        'Keranjang berubah atau checkout masih tertunda.',
      );
    }
    return CheckoutCartState(cart, [...pending.values, attempt]);
  }

  CheckoutCartState resolve(CheckoutAttempt attempt, {required bool success}) {
    if (pending[attempt.kantinId]?.requestId != attempt.requestId) {
      throw const CartException('Status checkout lokal berubah. Muat ulang.');
    }
    return CheckoutCartState(
      success
          ? CartData(cart.entries.where((e) => e.kantinId != attempt.kantinId))
          : cart,
      pending.values.where((a) => a.kantinId != attempt.kantinId),
    );
  }
}
