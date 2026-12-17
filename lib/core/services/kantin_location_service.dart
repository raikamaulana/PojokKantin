import 'package:flutter/foundation.dart';

import 'auth_service.dart';
import 'supabase_service.dart';

/// Mutasi lokasi khusus admin. RLS dan constraint tetap menjadi otoritas akhir.
class KantinLocationService {
  KantinLocationService._();

  /// Notifikasi lokal untuk memperbarui statistik dashboard setelah mutasi.
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static Future<void> _mutate(Future<void> Function() action) async {
    final userId = AuthService.currentUser?.id;
    if (userId == null) throw StateError('Pengguna belum login.');
    final profile = await AuthService.getCurrentProfile();
    if (profile['id'] != userId ||
        profile['role'] != 'admin' ||
        AuthService.currentUser?.id != userId) {
      throw StateError('Akses admin tidak tersedia.');
    }
    await action();
    if (AuthService.currentUser?.id != userId) {
      throw StateError('Session pengguna telah berubah.');
    }
    revision.value++;
  }

  static String _name(String value) {
    final result = value.trim();
    if (result.isEmpty) throw ArgumentError('Nama zona wajib diisi.');
    return result;
  }

  static String? _description(String value) {
    final result = value.trim();
    return result.isEmpty ? null : result;
  }

  static int _number(int value) {
    if (value < 1 || value > 2147483647) {
      throw ArgumentError('Nomor slot tidak valid.');
    }
    return value;
  }

  static Future<void> createZone({
    required String nama,
    required String deskripsi,
  }) => _mutate(() async {
    await SupabaseService.client
        .from('kantin_zones')
        .insert({
          'nama': _name(nama),
          'deskripsi': _description(deskripsi),
          'is_active': true,
        })
        .select('id')
        .single();
  });

  static Future<void> updateZone({
    required String id,
    required String nama,
    required String deskripsi,
  }) => _mutate(() async {
    await SupabaseService.client
        .from('kantin_zones')
        .update({'nama': _name(nama), 'deskripsi': _description(deskripsi)})
        .eq('id', id)
        .select('id')
        .single();
  });

  static Future<void> setZoneActive({
    required String id,
    required bool active,
  }) => _mutate(() async {
    await SupabaseService.client
        .from('kantin_zones')
        .update({'is_active': active})
        .eq('id', id)
        .eq('is_active', !active)
        .select('id')
        .single();
  });

  static Future<void> createSlot({
    required String zoneId,
    required int nomor,
  }) => _mutate(() async {
    await SupabaseService.client
        .from('kantin_slots')
        .insert({'zone_id': zoneId, 'nomor': _number(nomor), 'is_active': true})
        .select('id')
        .single();
  });

  static Future<void> updateSlotNumber({
    required String id,
    required int nomor,
  }) => _mutate(() async {
    await SupabaseService.client
        .from('kantin_slots')
        .update({'nomor': _number(nomor)})
        .eq('id', id)
        .select('id')
        .single();
  });

  static Future<void> setSlotActive({
    required String id,
    required bool active,
  }) => _mutate(() async {
    await SupabaseService.client
        .from('kantin_slots')
        .update({'is_active': active})
        .eq('id', id)
        .eq('is_active', !active)
        .select('id')
        .single();
  });
  static Future<void> deleteZone({required String id}) => _mutate(() async {
    await SupabaseService.client.rpc(
      'delete_kantin_zone',
      params: {'p_zone_id': id},
    );
  });

  static Future<void> deleteSlot({required String id}) => _mutate(() async {
    await SupabaseService.client.rpc(
      'delete_kantin_slot',
      params: {'p_slot_id': id},
    );
  });
}
