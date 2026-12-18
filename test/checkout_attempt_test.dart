import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pojokkantin/core/models/cart_model.dart';
import 'package:pojokkantin/core/models/checkout_attempt.dart';
import 'package:pojokkantin/core/models/pickup_window.dart';

const k1 = '10000000-0000-4000-8000-000000000001';
const k2 = '10000000-0000-4000-8000-000000000002';
const m1 = '20000000-0000-4000-8000-000000000001';
const m2 = '20000000-0000-4000-8000-000000000002';

CartEntry entry(String menu, String kantin, int qty) => CartEntry(
  menuId: menu,
  kantinId: kantin,
  kantinName: 'Kantin',
  nama: 'Menu',
  harga: 5000,
  jumlah: qty,
);

void main() {
  final a = entry(m1, k1, 2);
  final b = entry(m2, k2, 3);
  final cart = CartData([a, b]);
  CheckoutAttempt attempt({String note = ''}) => CheckoutAttempt(
    requestId: CheckoutAttempt.newRequestId(),
    kantinId: k1,
    entries: [a],
    pickup: DateTime.utc(2026, 12, 18, 5, 30),
    payment: CheckoutPayment.transfer,
    expectedTotal: 10000,
    note: note,
  );

  test('legacy JSON list remains readable', () {
    final state = CheckoutCartState.fromJson([a.toJson(), b.toJson()]);
    expect(state.cart.itemCount, 5);
    expect(state.pending, isEmpty);
  });

  test('request UUID and exact seven RPC params survive a restart', () {
    final request = attempt();
    final state = CheckoutCartState(cart, []).begin(request);
    final restored = CheckoutCartState.fromJson(
      jsonDecode(jsonEncode(state.toJson())),
    );
    final recovered = restored.pending[k1]!;
    expect(recovered.rpcParams, request.rpcParams);
    expect(recovered.rpcParams, {
      'p_kantin_id': k1,
      'p_items': [
        {'menu_id': m1, 'jumlah': 2},
      ],
      'p_jam_ambil': '2026-12-18T05:30:00.000Z',
      'p_metode_pembayaran': 'transfer',
      'p_checkout_request_id': request.requestId,
      'p_expected_total': 10000,
      'p_catatan_pesanan': '',
    });
    expect(CheckoutAttempt.uuidPattern.hasMatch(request.requestId), isTrue);
    expect(attempt().requestId, isNot(request.requestId));
  });

  test('note is immutable across retry and legacy JSON defaults empty', () {
    final request = attempt(note: '  Tanpa sambal  ');
    final saved = request.toJson();
    expect(
      CheckoutAttempt.fromJson(saved).rpcParams['p_catatan_pesanan'],
      'Tanpa sambal',
    );
    saved.remove('note');
    expect(CheckoutAttempt.fromJson(saved).note, '');
  });

  test('pending group locked, another group editable', () {
    final state = CheckoutCartState(cart, []).begin(attempt());
    expect(
      () => state.withCart(cart.remove(m1)),
      throwsA(isA<CartException>()),
    );
    expect(
      () => state.withCart(cart.setQuantity(m1, 1)),
      throwsA(isA<CartException>()),
    );
    expect(() => state.withCart(CartData([])), throwsA(isA<CartException>()));
    expect(() => state.begin(attempt()), throwsA(isA<CartException>()));
    expect(state.withCart(cart.setQuantity(m2, 4)).cart.quantityFor(m2), 4);
  });

  test(
    'confirmed success removes only its own group; rejection keeps cart',
    () {
      final request = attempt();
      final state = CheckoutCartState(cart, []).begin(request);
      final success = state.resolve(request, success: true);
      expect(success.pending, isEmpty);
      expect(success.cart.kantinIds, {k2});
      expect(success.cart.quantityFor(m2), 3);
      final rejected = state.resolve(request, success: false);
      expect(rejected.pending, isEmpty);
      expect(rejected.cart.itemCount, 5);
      expect(
        () => success.resolve(request, success: true),
        throwsA(isA<CartException>()),
      );
    },
  );

  test('stale draft cannot begin when cart quantities changed', () {
    final state = CheckoutCartState(cart.setQuantity(m1, 3), []);
    expect(() => state.begin(attempt()), throwsA(isA<CartException>()));
  });

  test('within operating hours, closing time is inclusive', () {
    final now = DateTime.utc(2026, 12, 18, 5, 10, 30); // 12:10:30 WIB
    final window = PickupWindow.forHours(
      now: now,
      opens: '07:00:00',
      closes: '16:00:00',
    );
    expect(window.outsideHours, isFalse);
    expect(window.maximum, DateTime.utc(2026, 12, 18, 9));
    expect(window.contains(now), isFalse);
    expect(window.contains(window.maximum), isTrue);
    expect(
      window.contains(window.maximum.add(const Duration(seconds: 1))),
      isFalse,
    );
    expect(window.choices.first, DateTime.utc(2026, 12, 18, 5, 27));
    expect(window.contains(now.add(const Duration(minutes: 14))), isFalse);
    expect(window.contains(now.add(const Duration(minutes: 15))), isTrue);
    expect(window.choices.last, window.maximum);
  });

  test('outside hours, open override allows 10 to 15 minutes', () {
    final now = DateTime.utc(2026, 12, 18, 11, 3, 30);
    final window = PickupWindow.forHours(
      now: now,
      opens: '07:00',
      closes: '16:00',
    );
    expect(window.outsideHours, isTrue);
    expect(window.maximum, now.add(const Duration(minutes: 15)));
    expect(window.choices.length, 4);
    expect(window.contains(now.add(const Duration(minutes: 9))), isFalse);
    expect(window.contains(now.add(const Duration(minutes: 10))), isTrue);
    expect(window.contains(now.add(const Duration(minutes: 15))), isTrue);
    expect(window.contains(now.add(const Duration(minutes: 16))), isFalse);
  });

  test('manual open before opening time has outside window', () {
    final now = DateTime.utc(2026, 12, 17, 23, 30); // 06:30 WIB
    final window = PickupWindow.forHours(
      now: now,
      opens: '07:00',
      closes: '16:00',
    );
    expect(window.outsideHours, isTrue);
    expect(window.minimum, now.add(const Duration(minutes: 10)));
    expect(window.maximum, now.add(const Duration(minutes: 15)));
  });

  test('exact closing time uses outside window', () {
    final now = DateTime.utc(2026, 12, 18, 9);
    final window = PickupWindow.forHours(
      now: now,
      opens: '07:00',
      closes: '16:00',
    );
    expect(window.outsideHours, isTrue);
    expect(window.minimum, now.add(const Duration(minutes: 10)));
    expect(window.maximum, now.add(const Duration(minutes: 15)));
  });

  test('midnight in WIB remains same day only', () {
    final now = DateTime.utc(2026, 12, 18, 16, 56); // 23:56 WIB
    final window = PickupWindow.forHours(
      now: now,
      opens: '07:00',
      closes: '16:00',
    );
    expect(window.choices, isEmpty);
    expect(window.contains(DateTime.utc(2026, 12, 18, 17)), isFalse);
  });

  test('invalid operating hours are blocked', () {
    expect(
      () => PickupWindow.forHours(
        now: DateTime.now(),
        opens: '17:00',
        closes: '07:00',
      ),
      throwsA(isA<CartException>()),
    );
    expect(
      () => PickupWindow.forHours(
        now: DateTime.now(),
        opens: '07:00',
        closes: '24:00:00',
      ),
      throwsA(isA<CartException>()),
    );
  });
  test('no slots if less than 15 minutes remain before close', () {
    final now = DateTime.utc(2026, 12, 18, 8, 50);
    final window = PickupWindow.forHours(
      now: now,
      opens: '07:00',
      closes: '16:00',
    );
    expect(window.choices, isEmpty);
    expect(window.contains(window.maximum), isFalse);
  });

  test('exactly 15 minutes before closing allows the closing minute', () {
    final now = DateTime.utc(2026, 12, 18, 8, 45);
    final window = PickupWindow.forHours(
      now: now,
      opens: '07:00',
      closes: '16:00',
    );
    expect(window.choices, [DateTime.utc(2026, 12, 18, 9)]);
    expect(window.contains(window.maximum), isTrue);
  });
}
