import 'package:flutter_test/flutter_test.dart';
import 'package:pojokkantin/core/models/active_order_model.dart';
import 'package:pojokkantin/core/models/admin_order_monitor_model.dart';
import 'package:pojokkantin/core/models/buyer_order_model.dart';
import 'package:pojokkantin/core/models/pickup_window.dart';
import 'package:pojokkantin/core/models/seller_order_model.dart';
import 'package:pojokkantin/core/route_guard.dart';
import 'package:pojokkantin/core/route_names.dart';

Map<String, dynamic> record(String status, String payment) => {
  'id': 'order-qa',
  'buyer_id': 'buyer-qa',
  'buyer_name': 'Pembeli QA',
  'kantin_id': 'kantin-qa',
  'nama_kantin': 'Kantin QA',
  'status': status,
  'status_pembayaran': payment,
  'metode_pembayaran': 'tunai',
  'total': '12000.00',
  'created_at': '2026-12-18T09:00:00Z',
  'jam_ambil': '2026-12-18T09:15:00Z',
  'catatan_pesanan': 'Tanpa sambal',
};

void main() {
  const scope = SellerKantinScope(id: 'kantin-qa', name: 'Kantin QA', status: 'approved');

  test('status across buyer, admin, seller uses same order snapshot', () {
    for (final (status, payment) in [
      ('menunggu', 'belum_lunas'),
      ('diproses', 'belum_lunas'),
      ('siap_diambil', 'belum_lunas'),
      ('siap_diambil', 'lunas'),
      ('selesai', 'lunas'),
      ('dibatalkan', 'belum_lunas'),
      ('dibatalkan', 'menunggu_refund'),
      ('dibatalkan', 'refunded'),
    ]) {
      final row = record(status, payment);
      final buyer = BuyerOrder.fromJson(row);
      final admin = AdminOrderRow.fromJson(row).order;
      final seller = SellerOrder.fromJson(row, scope);
      expect(admin.id, buyer.id);
      expect(admin.total, seller.total);
      expect(admin.status.value, seller.status.value);
      expect(admin.payment.value, seller.payment);
      expect(admin.note, buyer.note);
      expect(seller.pendingRefund, buyer.pendingRefund);
      final actions = seller.actions(canManage: true);
      expect(actions.contains(SellerOrderAction.finish),
          status == 'siap_diambil' && payment == 'lunas');
      expect(actions.contains(SellerOrderAction.refund),
          status == 'dibatalkan' && payment == 'menunggu_refund');
      expect(buyer.canCancel, status == 'menunggu');
      if (buyer.isActive) {
        final active = ActiveOrderModel.fromJson(row);
        expect(active.total, buyer.total);
        expect(active.status.value, status);
      } else {
        expect(() => ActiveOrderModel.fromJson(row), throwsStateError);
      }
    }
  });

  test('route matrix: buyer, seller and admin scopes', () {
    bool allowed(String route, String role, {bool completed = true}) =>
        RouteGuard.canAccess(route, {'role': role, 'profile_completed': completed});
    expect(allowed(AppRoutes.checkout, 'user'), isTrue);
    expect(allowed(AppRoutes.checkout, 'penjual'), isTrue);
    expect(allowed(AppRoutes.checkout, 'admin'), isFalse);
    expect(allowed(AppRoutes.kantinPesanan, 'user'), isFalse);
    expect(allowed(AppRoutes.kantinPesanan, 'penjual'), isTrue);
    expect(allowed(AppRoutes.kantinPesanan, 'admin'), isFalse);
    expect(allowed(AppRoutes.adminOrders, 'admin'), isTrue);
    expect(allowed(AppRoutes.adminOrders, 'penjual'), isFalse);
    expect(allowed(AppRoutes.adminOrders, 'user'), isFalse);
    expect(allowed(AppRoutes.checkout, 'user', completed: false), isFalse);
  });

  test('manual open before midnight never offers tomorrow', () {
    final now = DateTime.utc(2026, 12, 18, 16, 48); // 23:48 WIB
    final w = PickupWindow.forHours(now: now, opens: '07:00', closes: '16:00');
    expect(w.outsideHours, isTrue);
    expect(w.contains(now.add(const Duration(minutes: 10))), isTrue);
    expect(w.contains(now.add(const Duration(minutes: 12))), isFalse);
    expect(w.choices.every((slot) => PickupWindow.wib(slot).day == 18), isTrue);
  });

  test('exact closing time applies outside pickup window', () {
    final now = DateTime.utc(2026, 12, 18, 9);
    final w = PickupWindow.forHours(now: now, opens: '07:00', closes: '16:00');
    expect(w.outsideHours, isTrue);
    expect(w.contains(now.add(const Duration(minutes: 9))), isFalse);
    expect(w.contains(now.add(const Duration(minutes: 10))), isTrue);
    expect(w.contains(now.add(const Duration(minutes: 15))), isTrue);
    expect(w.contains(now.add(const Duration(minutes: 16))), isFalse);
  });
}
