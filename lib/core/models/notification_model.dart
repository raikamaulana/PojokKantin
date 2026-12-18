class NotificationModel {
  final String id;
  final String recipientId;
  final String type;
  final String title;
  final String message;
  final String referenceId;
  final DateTime createdAt;
  final DateTime? readAt;

  const NotificationModel({
    required this.id,
    required this.recipientId,
    required this.type,
    required this.title,
    required this.message,
    required this.referenceId,
    required this.createdAt,
    required this.readAt,
  });

  factory NotificationModel.fromJson(Map<String, dynamic> json) =>
      NotificationModel(
        id: json['id'] as String,
        recipientId: json['recipient_id'] as String,
        type: json['type'] as String,
        title: json['title'] as String,
        message: json['message'] as String,
        referenceId: json['reference_id'] as String,
        createdAt: DateTime.parse(json['created_at'] as String),
        readAt: json['read_at'] == null
            ? null
            : DateTime.parse(json['read_at'] as String),
      );

  // Keep incoming seller orders separate from buyer order updates.
  bool get isBuyerOrderEvent => const {
    'order_buyer_processing',
    'order_buyer_ready',
    'order_buyer_paid',
    'order_buyer_completed',
    'order_buyer_cancelled',
    'order_buyer_refund_pending',
    'order_buyer_refunded',
  }.contains(type);

  bool get isUnread => readAt == null;
  bool get isAdminApplication =>
      type == 'kantin_application_new' ||
      type == 'kantin_application_resubmitted';
  bool get isOwnerEvent => const {
    'kantin_application_approved',
    'kantin_application_rejected',
    'kantin_suspended',
    'kantin_reactivated',
    'kantin_archived',
  }.contains(type);
}
