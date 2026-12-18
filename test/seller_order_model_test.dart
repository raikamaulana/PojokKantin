import 'package:flutter_test/flutter_test.dart';
import 'package:pojokkantin/core/models/seller_order_model.dart';

const scope = SellerKantinScope(id: 'k1', name: 'Kantin', status: 'approved');

SellerOrder sample(String status, [String payment = 'belum_lunas']) =>
    SellerOrder.fromJson({
      'id': 'order-12345',
      'kantin_id': 'k1',
      'nama_kantin': null,
      'status': status,
      'status_pembayaran': payment,
      'metode_pembayaran': 'tunai',
      'total': '12000.00',
      'created_at': '2026-12-18T10:00:00Z',
      'jam_ambil': '2026-12-18T10:15:00Z',
    }, scope);

void main() {
  test('allowed actions follow server transitions', () {
    expect(sample('menunggu').actions(canManage: true), [
      SellerOrderAction.accept,
      SellerOrderAction.cancel,
    ]);
    expect(sample('diproses').actions(canManage: true), [
      SellerOrderAction.ready,
      SellerOrderAction.cancel,
    ]);
    expect(sample('siap_diambil').actions(canManage: true), [
      SellerOrderAction.pay,
      SellerOrderAction.cancel,
    ]);
    expect(sample('siap_diambil', 'lunas').actions(canManage: true), [
      SellerOrderAction.finish,
      SellerOrderAction.cancel,
    ]);
    expect(sample('selesai', 'lunas').actions(canManage: true), isEmpty);
  });

  test('refund and archived scopes', () {
    expect(sample('dibatalkan', 'menunggu_refund').actions(canManage: true), [
      SellerOrderAction.refund,
    ]);
    expect(sample('dibatalkan', 'refunded').actions(canManage: true), isEmpty);
    expect(sample('menunggu').actions(canManage: false), isEmpty);
    expect(
      const SellerKantinScope(
        id: 'k',
        name: 'K',
        status: 'suspended',
      ).canManage,
      isTrue,
    );
    expect(
      const SellerKantinScope(id: 'k', name: 'K', status: 'archived').canManage,
      isFalse,
    );
  });

  test('snapshot and WIB formatting', () {
    final order = sample('menunggu');
    expect(order.total, 12000);
    expect(order.kantinName, 'Kantin');
    expect(SellerOrder.wib(order.pickup), '18/12/2026 • 17:15 WIB');
  });

  test('buyer contact respects returned permission', () {
    expect(
      SellerOrderBuyer.fromJson({'can_contact': false, 'no_hp': '08'}).phone,
      isNull,
    );
    expect(
      SellerOrderBuyer.fromJson({'can_contact': true, 'no_hp': '08'}).phone,
      '08',
    );
  });
}
