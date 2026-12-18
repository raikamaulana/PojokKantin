import '../models/buyer_order_model.dart';
import 'auth_service.dart';
import 'supabase_service.dart';

class BuyerOrderService {
  BuyerOrderService._();
  static const _columns =
      'id,buyer_id,kantin_id,nama_kantin,status,status_pembayaran,metode_pembayaran,'
      'total,created_at,jam_ambil,processed_at,ready_at,completed_at,cancelled_at,'
      'cancelled_by,alasan_pembatalan,paid_at,refunded_at,catatan_pesanan';

  static void _check(String owner) {
    if (AuthService.currentUser?.id != owner) {
      throw StateError('Sesi pengguna berubah.');
    }
  }

  static Future<BuyerOrderPage> list(
    String owner,
    BuyerOrderFilter filter, {
    BuyerOrder? after,
  }) async {
    _check(owner);
    const size = 25;
    var query = SupabaseService.client
        .from('orders')
        .select(_columns)
        .eq('buyer_id', owner);
    const active =
        'status.in.(menunggu,diproses,siap_diambil),'
        'and(status.eq.dibatalkan,status_pembayaran.eq.menunggu_refund)';
    switch (filter) {
      case BuyerOrderFilter.all:
        break;
      case BuyerOrderFilter.active:
        if (after == null) {
          query = query.or(active);
        }
        break;
      case BuyerOrderFilter.completed:
        query = query.eq('status', 'selesai');
        break;
      case BuyerOrderFilter.cancelled:
        query = query.eq('status', 'dibatalkan');
        break;
    }
    if (after != null) {
      // Stable newest-first keyset: timestamp then UUID, no offset shifts.
      final date = after.created.toIso8601String();
      final cursor =
          'created_at.lt.$date,and(created_at.eq.$date,id.lt.${after.id})';
      query = query.or(
        filter == BuyerOrderFilter.active
            ? 'and(or($active),or($cursor))'
            : cursor,
      );
    }
    final rows = await query
        .order('created_at', ascending: false)
        .order('id', ascending: false)
        .limit(size + 1);
    _check(owner);
    return BuyerOrderPage(
      List.unmodifiable(rows.take(size).map(BuyerOrder.fromJson)),
      rows.length > size,
    );
  }

  static Future<Map<String, dynamic>> _row(String owner, String orderId) async {
    _check(owner);
    final row = await SupabaseService.client
        .from('orders')
        .select(_columns)
        .eq('buyer_id', owner)
        .eq('id', orderId)
        .maybeSingle();
    _check(owner);
    if (row == null) {
      throw StateError('Pesanan tidak tersedia.');
    }
    return row;
  }

  static Future<BuyerOrderDetail> detail(String owner, String orderId) async {
    final row = await _row(owner, orderId);
    final items = await SupabaseService.client
        .from('order_items')
        .select('nama_menu,jumlah,harga_satuan,subtotal')
        .eq('order_id', orderId)
        .eq('kantin_id', row['kantin_id'] as String)
        .order('id')
        .limit(100);
    _check(owner);
    return BuyerOrderDetail(
      BuyerOrder.fromJson(row),
      List.unmodifiable(items.map(BuyerOrderItem.fromJson)),
    );
  }

  static Future<void> cancel(
    String owner,
    String orderId,
    String reason,
  ) async {
    final cleaned = reason.trim();
    if (cleaned.isEmpty || cleaned.length > 500) {
      throw ArgumentError(
        'Alasan pembatalan wajib diisi (maksimal 500 karakter).',
      );
    }
    final latest = BuyerOrder.fromJson(await _row(owner, orderId));
    if (!latest.canCancel) {
      throw StateError('Pesanan sudah tidak dapat dibatalkan oleh pembeli.');
    }
    _check(owner);
    await SupabaseService.client.rpc(
      'cancel_order',
      params: {'p_order_id': orderId, 'p_alasan': cleaned},
    );
    _check(owner);
  }
}
