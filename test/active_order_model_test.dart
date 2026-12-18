import 'package:flutter_test/flutter_test.dart';
import 'package:pojokkantin/core/models/active_order_model.dart';

Map<String, dynamic> row(String status) => {
  'id': 'order-a',
  'nama_kantin': 'Kantin Nusantara',
  'status': status,
  'jam_ambil': '2026-12-18T09:40:00Z',
  'total': '25000.00',
  'metode_pembayaran': 'tunai',
  'status_pembayaran': 'belum_lunas',
};

void main() {
  test('active status maps to real three stages', () {
    expect(ActiveOrderModel.fromJson(row('menunggu')).status.step, 1);
    expect(ActiveOrderModel.fromJson(row('diproses')).status.step, 2);
    expect(ActiveOrderModel.fromJson(row('siap_diambil')).status.step, 3);
  });

  test('numeric total and WIB target parse correctly', () {
    final order = ActiveOrderModel.fromJson(row('diproses'));
    expect(order.total, 25000);
    expect(order.pickupLabel, '18/12/2026 • 16:40 WIB');
  });

  test('cancelled paid order stays active only until refund completion', () {
    final pending = row('dibatalkan')
      ..['status_pembayaran'] = 'menunggu_refund';
    expect(
      ActiveOrderModel.fromJson(pending).status,
      ActiveOrderStatus.refundPending,
    );
    pending['status_pembayaran'] = 'refunded';
    expect(() => ActiveOrderModel.fromJson(pending), throwsStateError);
  });

  test('legacy missing pickup and name are supported', () {
    final legacy = row('menunggu')
      ..['jam_ambil'] = null
      ..['nama_kantin'] = null;
    final order = ActiveOrderModel.fromJson(legacy);
    expect(order.pickupLabel, 'Tidak tersedia');
    expect(order.kantinName, 'Kantin');
  });

  test('completed/cancelled orders are not active stages', () {
    expect(() => ActiveOrderModel.fromJson(row('selesai')), throwsStateError);
    expect(
      () => ActiveOrderModel.fromJson(row('dibatalkan')),
      throwsStateError,
    );
  });
}
