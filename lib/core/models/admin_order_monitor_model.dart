import 'buyer_order_model.dart';

enum AdminOrderPeriod {
  today('today', 'Hari ini'),
  week('week', '7 hari'),
  all('all', 'Semua waktu');

  const AdminOrderPeriod(this.value, this.label);
  final String value, label;
}

class AdminOrderRow {
  const AdminOrderRow(this.order, this.buyerId, this.buyerName);
  final BuyerOrder order;
  final String buyerId, buyerName;

  factory AdminOrderRow.fromJson(Map<String, dynamic> row) => AdminOrderRow(
    BuyerOrder.fromJson(row),
    row['buyer_id'] as String,
    row['buyer_name'] as String,
  );
}

class AdminOrderSummary {
  const AdminOrderSummary({
    required this.total,
    required this.active,
    required this.completed,
    required this.cancelled,
    required this.pendingRefund,
    required this.refunded,
    required this.completedValue,
    required this.pendingRefundValue,
  });

  final int total, active, completed, cancelled, pendingRefund, refunded;
  final int completedValue, pendingRefundValue;

  factory AdminOrderSummary.fromJson(Map<String, dynamic> row) =>
      AdminOrderSummary(
        total: BuyerOrder.amount(row['total_count']),
        active: BuyerOrder.amount(row['active_count']),
        completed: BuyerOrder.amount(row['completed_count']),
        cancelled: BuyerOrder.amount(row['cancelled_count']),
        pendingRefund: BuyerOrder.amount(row['pending_refund_count']),
        refunded: BuyerOrder.amount(row['refunded_count']),
        completedValue: BuyerOrder.amount(row['completed_value']),
        pendingRefundValue: BuyerOrder.amount(row['pending_refund_value']),
      );
}

class AdminOrderPage {
  const AdminOrderPage(this.summary, this.rows, this.hasMore);
  final AdminOrderSummary summary;
  final List<AdminOrderRow> rows;
  final bool hasMore;

  factory AdminOrderPage.fromJson(Map<String, dynamic> row) => AdminOrderPage(
    AdminOrderSummary.fromJson(
      Map<String, dynamic>.from(row['summary'] as Map),
    ),
    List.unmodifiable(
      (row['orders'] as List).map(
        (item) =>
            AdminOrderRow.fromJson(Map<String, dynamic>.from(item as Map)),
      ),
    ),
    row['has_more'] == true,
  );
}

class AdminOrderDetail {
  const AdminOrderDetail(
    this.row,
    this.items, {
    this.paidBy,
    this.refundedBy,
    this.cancelledBy,
  });
  final AdminOrderRow row;
  final List<BuyerOrderItem> items;
  final String? paidBy, refundedBy, cancelledBy;

  factory AdminOrderDetail.fromJson(Map<String, dynamic> json) {
    final row = Map<String, dynamic>.from(json['order'] as Map);
    return AdminOrderDetail(
      AdminOrderRow.fromJson(row),
      List.unmodifiable(
        (json['items'] as List).map(
          (item) =>
              BuyerOrderItem.fromJson(Map<String, dynamic>.from(item as Map)),
        ),
      ),
      paidBy: row['paid_by'] as String?,
      refundedBy: row['refunded_by'] as String?,
      cancelledBy: row['cancelled_by'] as String?,
    );
  }
}
