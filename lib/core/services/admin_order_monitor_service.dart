import '../models/admin_order_monitor_model.dart';
import '../models/buyer_order_model.dart';
import 'auth_service.dart';
import 'supabase_service.dart';

class AdminOrderMonitorService {
  AdminOrderMonitorService._();

  static void _check(String owner) {
    if (AuthService.currentUser?.id != owner) {
      throw StateError('Sesi pengguna berubah.');
    }
  }

  static Future<AdminOrderPage> list(
    String owner, {
    required AdminOrderPeriod period,
    required String status,
    required String payment,
    required String search,
    BuyerOrder? after,
  }) async {
    _check(owner);
    final response = await SupabaseService.client
        .rpc(
          'admin_order_monitor',
          params: {
            'p_period': period.value,
            'p_status': status,
            'p_payment': payment,
            'p_query': search.trim(),
            'p_after_created': after?.created.toUtc().toIso8601String(),
            'p_after_id': after?.id,
          },
        )
        .timeout(const Duration(seconds: 20));
    _check(owner);
    return AdminOrderPage.fromJson(Map<String, dynamic>.from(response as Map));
  }

  static Future<AdminOrderDetail> detail(String owner, String id) async {
    _check(owner);
    final response = await SupabaseService.client
        .rpc('admin_order_monitor_detail', params: {'p_order_id': id})
        .timeout(const Duration(seconds: 20));
    _check(owner);
    return AdminOrderDetail.fromJson(
      Map<String, dynamic>.from(response as Map),
    );
  }
}
