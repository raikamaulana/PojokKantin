import '../models/active_order_model.dart';
import 'auth_service.dart';
import 'supabase_service.dart';

/// Read-only buyer activity. No permission changes and no dummy orders.
class ActiveOrderService {
  ActiveOrderService._();

  static Future<List<ActiveOrderModel>> list(String owner) async {
    if (AuthService.currentUser?.id != owner) {
      throw StateError('Sesi pengguna berubah.');
    }
    const columns =
        'id,nama_kantin,status,jam_ambil,total,metode_pembayaran,status_pembayaran';
    const pageSize = 100;
    final orders = <ActiveOrderModel>[];
    // Stable pagination (UUID order) to avoid silently truncating active orders.
    String? after;
    while (true) {
      if (AuthService.currentUser?.id != owner) {
        throw StateError('Sesi pengguna berubah.');
      }
      var query = SupabaseService.client
          .from('orders')
          .select(columns)
          .eq('buyer_id', owner)
          .or(
            'status.in.(menunggu,diproses,siap_diambil),and(status.eq.dibatalkan,status_pembayaran.eq.menunggu_refund)',
          );
      if (after != null) {
        query = query.gt('id', after);
      }
      final rows = await query.order('id').limit(pageSize);
      if (AuthService.currentUser?.id != owner) {
        throw StateError('Sesi pengguna berubah.');
      }
      if (rows.isEmpty) {
        break;
      }
      orders.addAll(rows.map(ActiveOrderModel.fromJson));
      after = rows.last['id'] as String;
      if (rows.length < pageSize) {
        break;
      }
    }
    orders.sort((a, b) {
      final result = b.status.step.compareTo(a.status.step);
      return result == 0
          ? (a.pickup ?? DateTime.utc(9999)).compareTo(
              b.pickup ?? DateTime.utc(9999),
            )
          : result;
    });
    return List.unmodifiable(orders);
  }
}
