import 'package:flutter_test/flutter_test.dart';
import 'package:pojokkantin/core/models/notification_model.dart';

NotificationModel notice(String type, {bool read = false}) =>
    NotificationModel.fromJson({
      'id': 'notification-1',
      'recipient_id': 'buyer-1',
      'reference_id': 'order-1',
      'type': type,
      'title': 'Test',
      'message': 'Test message',
      'created_at': '2026-12-18T10:00:00Z',
      'read_at': read ? '2026-12-18T10:01:00Z' : null,
    });

void main() {
  test('all seven buyer order events use the buyer detail destination', () {
    for (final type in const [
      'order_buyer_processing',
      'order_buyer_ready',
      'order_buyer_paid',
      'order_buyer_completed',
      'order_buyer_cancelled',
      'order_buyer_refund_pending',
      'order_buyer_refunded',
    ]) {
      final item = notice(type);
      expect(item.isBuyerOrderEvent, isTrue, reason: type);
      expect(item.referenceId, 'order-1');
      expect(item.isUnread, isTrue);
      expect(item.isOwnerEvent, isFalse);
      expect(item.isAdminApplication, isFalse);
    }
  });

  test('existing seller and administrative types remain distinct', () {
    expect(notice('order_created').isBuyerOrderEvent, isFalse);
    expect(notice('kantin_application_new').isAdminApplication, isTrue);
    expect(notice('kantin_application_approved').isOwnerEvent, isTrue);
    expect(notice('kantin_request_admin').isBuyerOrderEvent, isFalse);
    expect(notice('unknown_event').isBuyerOrderEvent, isFalse);
  });

  test('reading a notification preserves the order reference', () {
    final item = notice('order_buyer_ready', read: true);
    expect(item.isUnread, isFalse);
    expect(item.referenceId, 'order-1');
    expect(item.isBuyerOrderEvent, isTrue);
  });
}
