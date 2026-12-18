import '../models/seller_order_model.dart';
import 'auth_service.dart';
import 'supabase_service.dart';

class SellerOrderService {
  SellerOrderService._();

  static const _columns =
      'id,kantin_id,nama_kantin,status,status_pembayaran,metode_pembayaran,'
      'total,created_at,jam_ambil,processed_at,ready_at,completed_at,'
      'cancelled_at,alasan_pembatalan,paid_at,refunded_at,catatan_pesanan';

  static void _check(String owner) {
    if (AuthService.currentUser?.id != owner) {
      throw StateError('Sesi pengguna berubah.');
    }
  }

  static Future<List<SellerKantinScope>> scopes(String owner) async {
    _check(owner);
    final rows = await SupabaseService.client
        .from('kantins')
        .select('id,nama,status')
        .eq('owner_id', owner)
        .inFilter('status', ['approved', 'suspended', 'archived']);
    _check(owner);
    return rows.map(SellerKantinScope.fromJson).toList();
  }

  static Future<bool> hasWaiting(String owner) async {
    final owned = await scopes(owner);
    if (owned.isEmpty) {
      return false;
    }
    _check(owner);
    final rows = await SupabaseService.client
        .from('orders')
        .select('id')
        .inFilter('kantin_id', owned.map((scope) => scope.id).toList())
        .eq('status', 'menunggu')
        .limit(1);
    _check(owner);
    return rows.isNotEmpty;
  }

  // UUID pagination avoids silently truncating ongoing orders at PostgREST limit.
  static Future<List<SellerOrder>> list(
    String owner, {
    required bool history,
  }) async {
    final owned = await scopes(owner);
    final scopeById = {for (final scope in owned) scope.id: scope};
    if (owned.isEmpty) {
      return [];
    }
    final result = <SellerOrder>[];
    String? after;
    const size = 100;
    while (true) {
      _check(owner);
      var query = SupabaseService.client
          .from('orders')
          .select(_columns)
          .inFilter('kantin_id', scopeById.keys.toList());
      if (history) {
        query = query.inFilter('status', ['selesai', 'dibatalkan']);
      } else {
        query = query.or(
          'status.in.(menunggu,diproses,siap_diambil),and(status.eq.dibatalkan,status_pembayaran.eq.menunggu_refund)',
        );
      }
      if (after != null) {
        query = query.gt('id', after);
      }
      final rows = await query.order('id').limit(size);
      _check(owner);
      for (final row in rows) {
        final scope = scopeById[row['kantin_id']];
        if (scope != null) {
          result.add(SellerOrder.fromJson(row, scope));
        }
      }
      if (rows.length < size) {
        break;
      }
      after = rows.last['id'] as String;
    }
    if (history) {
      result.sort((a, b) => b.created.compareTo(a.created));
    } else {
      result.sort((a, b) {
        final aTime = a.pickup ?? a.created;
        final bTime = b.pickup ?? b.created;
        final byTime = aTime.compareTo(bTime);
        return byTime == 0 ? a.id.compareTo(b.id) : byTime;
      });
    }
    return List.unmodifiable(result);
  }

  static Future<({SellerOrder order, SellerKantinScope scope})> _get(
    String owner,
    String orderId,
    String kantinId,
  ) async {
    final owned = await scopes(owner);
    final matching = owned.where((scope) => scope.id == kantinId);
    if (matching.length != 1) {
      throw StateError('Kantin tidak dapat diakses.');
    }
    final scope = matching.single;
    _check(owner);
    final row = await SupabaseService.client
        .from('orders')
        .select(_columns)
        .eq('id', orderId)
        .eq('kantin_id', kantinId)
        .maybeSingle();
    _check(owner);
    if (row == null) {
      throw StateError('Pesanan tidak ditemukan.');
    }
    return (order: SellerOrder.fromJson(row, scope), scope: scope);
  }

  static Future<SellerOrder?> findById(String owner, String id) async {
    final owned = await scopes(owner);
    final byId = {for (final scope in owned) scope.id: scope};
    if (byId.isEmpty) {
      return null;
    }
    _check(owner);
    final row = await SupabaseService.client
        .from('orders')
        .select(_columns)
        .eq('id', id)
        .inFilter('kantin_id', byId.keys.toList())
        .maybeSingle();
    _check(owner);
    if (row == null) {
      return null;
    }
    final scope = byId[row['kantin_id']];
    return scope == null ? null : SellerOrder.fromJson(row, scope);
  }

  static Future<SellerOrderDetail> detail(
    String owner,
    String orderId,
    String kantinId,
  ) async {
    final data = await _get(owner, orderId, kantinId);
    final rows = await SupabaseService.client
        .from('order_items')
        .select('nama_menu,jumlah,harga_satuan,subtotal')
        .eq('order_id', orderId)
        .eq('kantin_id', kantinId)
        .order('id')
        .limit(100);
    _check(owner);
    // Buyer name/identity/phone exclusively via scoped RPC. Never read profiles directly.
    SellerOrderBuyer? buyer;
    var failed = false;
    try {
      final response = await SupabaseService.client.rpc(
        'get_order_buyer',
        params: {'p_order_id': orderId},
      );
      _check(owner);
      if (response is! List) {
        throw const FormatException('Profil pembeli tidak valid.');
      }
      if (response.isNotEmpty) {
        buyer = SellerOrderBuyer.fromJson(
          Map<String, dynamic>.from(response.single as Map),
        );
      }
    } catch (_) {
      _check(owner);
      failed = true;
    }
    // Recheck existence and ownership after fetching personal data.
    final latest = await _get(owner, orderId, kantinId);
    _check(owner);
    if (latest.order.status != data.order.status ||
        latest.order.payment != data.order.payment ||
        latest.scope.status != data.scope.status) {
      // Avoid rendering phone collected under a previous authorization state.
      buyer = null;
      failed = true;
    }
    return SellerOrderDetail(
      latest.order,
      latest.scope,
      rows.map(SellerOrderItem.fromJson).toList(),
      buyer,
      failed,
    );
  }

  static Future<void> act(
    String owner,
    SellerOrder expected,
    SellerOrderAction action, {
    String? reason,
  }) async {
    final latest = await _get(owner, expected.id, expected.kantinId);
    final current = latest.order;
    if (current.status != expected.status ||
        current.payment != expected.payment ||
        !current.actions(canManage: latest.scope.canManage).contains(action)) {
      throw StateError('Status berubah. Periksa pesanan terbaru.');
    }
    _check(owner);
    final params = <String, dynamic>{'p_order_id': current.id};
    // Server validates ownership/transitions; no direct table updates.
    switch (action) {
      case SellerOrderAction.accept:
      case SellerOrderAction.ready:
      case SellerOrderAction.finish:
        final status = switch (action) {
          SellerOrderAction.accept => 'diproses',
          SellerOrderAction.ready => 'siap_diambil',
          _ => 'selesai',
        };
        await SupabaseService.client.rpc(
          'update_order_status',
          params: {...params, 'p_status': status},
        );
        break;
      case SellerOrderAction.cancel:
        final trimmed = reason?.trim() ?? '';
        if (trimmed.isEmpty || trimmed.length > 500) {
          throw ArgumentError(
            'Alasan pembatalan wajib diisi (maks. 500 karakter).',
          );
        }
        await SupabaseService.client.rpc(
          'cancel_order',
          params: {...params, 'p_alasan': trimmed},
        );
        break;
      case SellerOrderAction.pay:
        await SupabaseService.client.rpc('confirm_payment', params: params);
        break;
      case SellerOrderAction.refund:
        await SupabaseService.client.rpc('confirm_refund', params: params);
        break;
    }
    _check(owner);
  }
}
