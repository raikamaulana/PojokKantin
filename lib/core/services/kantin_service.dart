import '../models/kantin_location.dart';
import '../models/kantin_model.dart';
import '../models/kantin_registration_status.dart';
import 'auth_service.dart';
import 'supabase_service.dart';

// Fondasi read-only. Mutasi dan upload ditambahkan saat UI terkait dibuat.
class KantinService {
  KantinService._();

  // Jangan select('*') pada kantins: kolom administratif dibatasi GRANT.
  static const publicColumns =
      'id,owner_id,slot_id,nama,deskripsi,'
      'jam_buka,jam_tutup,status,is_open,image_url,created_at,updated_at';

  static Future<T> _withSession<T>(Future<T> Function() action) async {
    final userId = AuthService.currentUser?.id;
    if (userId == null) throw StateError('Pengguna belum login.');
    final result = await action();
    if (AuthService.currentUser?.id != userId) {
      throw StateError('Session pengguna telah berubah.');
    }
    return result;
  }

  static List<Map<String, dynamic>> _rows(dynamic data) {
    if (data is! List) {
      throw const FormatException('Respons daftar tidak valid.');
    }
    return data.map((row) => Map<String, dynamic>.from(row as Map)).toList();
  }

  static Future<List<KantinSlot>> getSlots() => _withSession(() async {
    final data = await SupabaseService.client.rpc('get_kantin_slots');
    return _rows(data).map(KantinSlot.fromJson).toList();
  });

  static Future<List<KantinZone>> getZones() => _withSession(() async {
    final data = await SupabaseService.client
        .from('kantin_zones')
        .select('id,nama,deskripsi,is_active')
        .order('nama');
    return _rows(data).map(KantinZone.fromJson).toList();
  });

  static Future<List<KantinModel>> getApprovedKantins() => _withSession(
    () async {
      final data = await SupabaseService.client
          .from('kantins')
          .select(publicColumns)
          .eq('status', KantinRegistrationStatus.approved.value)
          .order('nama');
      final slots = {for (final slot in await getSlots()) slot.id: slot};
      return _rows(data)
          .map((row) => KantinModel.fromJson(row, slot: slots[row['slot_id']]))
          .toList();
    },
  );

  static Future<List<KantinModel>> getMyKantins() => _withSession(() async {
    final data = await SupabaseService.client.rpc('get_my_kantins');
    return _rows(data).map((row) => KantinModel.fromJson(row)).toList();
  });

  // RPC admin memvalidasi role di server, bukan hanya di Flutter.
  static Future<List<KantinModel>> getAdminKantins() => _withSession(() async {
    final data = await SupabaseService.client.rpc('get_admin_kantins');
    final slots = {for (final slot in await getSlots()) slot.id: slot};
    return _rows(data)
        .map((row) => KantinModel.fromJson(row, slot: slots[row['slot_id']]))
        .toList();
  });

  static Future<KantinModel?> getAdminKantinDetail(String kantinId) =>
      _withSession(() async {
        final data = await SupabaseService.client.rpc(
          'get_admin_kantin_detail',
          params: {'p_kantin_id': kantinId},
        );
        final rows = _rows(data);
        if (rows.isEmpty) return null;
        final row = rows.single;
        final slots = {for (final slot in await getSlots()) slot.id: slot};
        return KantinModel.fromJson(row, slot: slots[row['slot_id']]);
      });
}
