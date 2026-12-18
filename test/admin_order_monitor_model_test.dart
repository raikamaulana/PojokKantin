import 'package:flutter_test/flutter_test.dart';
import 'package:pojokkantin/core/models/admin_order_monitor_model.dart';
import 'package:pojokkantin/core/models/buyer_order_model.dart';
import 'package:pojokkantin/core/route_guard.dart';
import 'package:pojokkantin/core/route_names.dart';

Map<String, dynamic> order() => {
  'id': 'order-1',
  'buyer_id': 'buyer-1',
  'buyer_name': 'Pembeli A',
  'nama_kantin': 'Kantin A',
  'status': 'dibatalkan',
  'status_pembayaran': 'menunggu_refund',
  'metode_pembayaran': 'transfer',
  'total': '25000.00',
  'created_at': '2026-12-18T09:00:00Z',
  'jam_ambil': null,
};

void main() {
  test('admin monitor route is excluded from buyer and seller routes', () {
    for (final role in ['user', 'penjual']) {
      expect(
        RouteGuard.canAccess(AppRoutes.adminOrders, {
          'role': role,
          'profile_completed': true,
        }),
        isFalse,
      );
    }
    expect(
      RouteGuard.canAccess(AppRoutes.adminOrders, {
        'role': 'admin',
        'profile_completed': true,
      }),
      isTrue,
    );
  });

  test('paged response includes accurate independent summary', () {
    final page = AdminOrderPage.fromJson({
      'summary': {
        'total_count': 40,
        'active_count': 10,
        'completed_count': 20,
        'cancelled_count': 10,
        'pending_refund_count': 3,
        'refunded_count': 2,
        'completed_value': '500000.00',
        'pending_refund_value': 75000,
      },
      'orders': [order()],
      'has_more': true,
    });
    expect(page.summary.total, 40);
    expect(page.summary.completedValue, 500000);
    expect(page.summary.pendingRefundValue, 75000);
    expect(page.rows.single.buyerName, 'Pembeli A');
    expect(page.rows.single.order.pendingRefund, isTrue);
    expect(page.hasMore, isTrue);
  });

  test('details preserve snapshot and actor metadata', () {
    final data = order()
      ..['paid_by'] = 'seller-1'
      ..['cancelled_by'] = 'seller-1'
      ..['catatan_pesanan'] = 'Tanpa sambal';
    final detail = AdminOrderDetail.fromJson({
      'order': data,
      'items': [
        {
          'nama_menu': 'Ayam',
          'jumlah': 2,
          'harga_satuan': 12500,
          'subtotal': 25000,
        },
      ],
    });
    expect(detail.row.order.payment, BuyerPaymentStatus.refundPending);
    expect(detail.row.order.note, 'Tanpa sambal');
    expect(detail.paidBy, 'seller-1');
    expect(detail.cancelledBy, 'seller-1');
    expect(detail.row.order.cancelledByBuyer, isFalse);
    expect(detail.items.single.subtotal, 25000);
  });
}
