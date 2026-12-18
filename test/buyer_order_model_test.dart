import 'package:flutter_test/flutter_test.dart';
import 'package:pojokkantin/core/models/buyer_order_model.dart';

Map<String, dynamic> row(String status, String payment) => {
  'id': 'abcd1234-1111-2222-3333-444455556666',
  'buyer_id': 'buyer-a',
  'nama_kantin': 'Kantin Nusantara',
  'status': status,
  'status_pembayaran': payment,
  'metode_pembayaran': 'tunai',
  'total': '24000.00',
  'created_at': '2026-12-18T09:00:00Z',
  'jam_ambil': '2026-12-18T09:15:00Z',
  'catatan_pesanan': 'Tanpa sambal',
};

void main() {
  test('only waiting buyer can cancel and only ready can pick up', () {
    for (final status in BuyerOrderStatus.values) {
      final order = BuyerOrder.fromJson(row(status.value, 'belum_lunas'));
      expect(order.canCancel, status == BuyerOrderStatus.waiting);
      expect(order.canPickup, status == BuyerOrderStatus.ready);
      expect(
        order.isActive,
        [
          BuyerOrderStatus.waiting,
          BuyerOrderStatus.processing,
          BuyerOrderStatus.ready,
        ].contains(status),
      );
    }
  });

  test('pending refund remains active, completed refund is historical', () {
    final pending = BuyerOrder.fromJson(row('dibatalkan', 'menunggu_refund'));
    expect(pending.pendingRefund, isTrue);
    expect(pending.isActive, isTrue);
    expect(pending.canCancel, isFalse);
    final refunded = BuyerOrder.fromJson(row('dibatalkan', 'refunded'));
    expect(refunded.isActive, isFalse);
    expect(refunded.payment.label, 'Dana dikembalikan');
  });

  test('snapshots and WIB are used; legacy nullable pickup is safe', () {
    final order = BuyerOrder.fromJson(row('menunggu', 'belum_lunas'));
    expect(order.shortId, 'ABCD1234');
    expect(order.note, 'Tanpa sambal');
    expect(order.total, 24000);
    expect(BuyerOrder.wib(order.pickup), '18/12/2026 • 16:15 WIB');
    final legacy = row('menunggu', 'belum_lunas')
      ..['jam_ambil'] = null
      ..['nama_kantin'] = null;
    final result = BuyerOrder.fromJson(legacy);
    expect(result.kantinName, 'Kantin');
    expect(BuyerOrder.wib(result.pickup), 'Tidak tersedia');
  });

  test('timeline reflects server timestamps and cancellation actor', () {
    final data = row('dibatalkan', 'refunded')
      ..['processed_at'] = '2026-12-18T09:02:00Z'
      ..['ready_at'] = '2026-12-18T09:05:00Z'
      ..['paid_at'] = '2026-12-18T09:06:00Z'
      ..['cancelled_at'] = '2026-12-18T09:07:00Z'
      ..['refunded_at'] = '2026-12-18T09:08:00Z'
      ..['cancelled_by'] = 'buyer-a';
    final order = BuyerOrder.fromJson(data);
    expect(order.cancelledByBuyer, isTrue);
    expect(order.timeline.map((event) => event.label), [
      'Pesanan dibuat',
      'Pesanan diterima',
      'Siap diambil',
      'Pembayaran diterima',
      'Pesanan dibatalkan',
      'Dana dikembalikan',
    ]);
  });

  test('order item price uses transaction snapshot', () {
    final item = BuyerOrderItem.fromJson({
      'nama_menu': 'Nasi',
      'jumlah': 2,
      'harga_satuan': '12000.00',
      'subtotal': '24000.00',
    });
    expect(item.name, 'Nasi');
    expect(item.quantity, 2);
    expect(item.unitPrice, 12000);
    expect(item.subtotal, 24000);
  });
}
