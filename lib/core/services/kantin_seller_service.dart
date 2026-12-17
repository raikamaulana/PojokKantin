import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/kantin_model.dart';
import '../models/kantin_registration_status.dart';
import '../models/user_profile.dart';
import 'auth_service.dart';
import 'kantin_service.dart';
import 'profile_service.dart';
import 'supabase_service.dart';

class SellerDashboardData {
  final UserProfile profile;
  final KantinModel? kantin;
  final SellerDashboardStats? stats;

  const SellerDashboardData(this.profile, this.kantin, this.stats);
}

class SellerDashboardStats {
  final int menuCount;
  final int pendingOrders;
  final int activeOrders;
  final int completedOrders;

  const SellerDashboardStats({
    required this.menuCount,
    required this.pendingOrders,
    required this.activeOrders,
    required this.completedOrders,
  });
}

class KantinSellerService {
  KantinSellerService._();

  static void _checkSession(String ownerId) {
    if (AuthService.currentUser?.id != ownerId) {
      throw StateError('Sesi pengguna berubah.');
    }
  }

  static Future<SellerDashboardData> getDashboard(String ownerId) async {
    _checkSession(ownerId);
    final profile = await ProfileService.getMyProfile();
    _checkSession(ownerId);
    if (profile.id != ownerId || !profile.profileCompleted) {
      throw StateError('Profil pengguna tidak sesuai.');
    }
    if (!profile.isPenjual) {
      return SellerDashboardData(profile, null, null);
    }
    final rows = await KantinService.getMyKantins();
    _checkSession(ownerId);
    final active = rows
        .where(
          (k) =>
              k.ownerId == ownerId &&
              (k.status == KantinRegistrationStatus.approved ||
                  k.status == KantinRegistrationStatus.suspended),
        )
        .toList();
    if (active.length != 1) {
      return SellerDashboardData(profile, null, null);
    }
    final kantin = active.single;
    // Statistik tidak menentukan apakah status operasional dapat dimuat.
    SellerDashboardStats? stats;
    try {
      stats = await _getStats(ownerId, kantin.id);
    } catch (_) {
      // Jangan tampilkan angka nol palsu saat permintaan statistik gagal.
    }
    _checkSession(ownerId);
    return SellerDashboardData(profile, kantin, stats);
  }

  static Future<SellerDashboardStats> _getStats(
    String ownerId,
    String kantinId,
  ) async {
    _checkSession(ownerId);
    final client = SupabaseService.client;
    final values = await Future.wait<int>([
      client
          .from('menus')
          .count(CountOption.exact)
          .eq('kantin_id', kantinId)
          .isFilter('deleted_at', null),
      client
          .from('orders')
          .count(CountOption.exact)
          .eq('kantin_id', kantinId)
          .eq('status', 'menunggu'),
      client
          .from('orders')
          .count(CountOption.exact)
          .eq('kantin_id', kantinId)
          .inFilter('status', ['menunggu', 'diproses', 'siap_diambil']),
      client
          .from('orders')
          .count(CountOption.exact)
          .eq('kantin_id', kantinId)
          .eq('status', 'selesai')
          .eq('status_pembayaran', 'lunas'),
    ]);
    _checkSession(ownerId);
    return SellerDashboardStats(
      menuCount: values[0],
      pendingOrders: values[1],
      activeOrders: values[2],
      completedOrders: values[3],
    );
  }

  static Future<void> setOpen({
    required String ownerId,
    required String kantinId,
    required bool isOpen,
  }) async {
    _checkSession(ownerId);
    final profile = await ProfileService.getMyProfile();
    _checkSession(ownerId);
    if (profile.id != ownerId ||
        !profile.isPenjual ||
        !profile.profileCompleted) {
      throw StateError('Akses penjual diperlukan.');
    }
    final rows = await KantinService.getMyKantins();
    _checkSession(ownerId);
    if (!rows.any(
      (k) => k.id == kantinId && k.ownerId == ownerId && k.isApproved,
    )) {
      throw StateError('Kantin tidak dapat dioperasikan.');
    }
    await SupabaseService.client.rpc(
      'set_kantin_open',
      params: {'p_kantin_id': kantinId, 'p_is_open': isOpen},
    );
    _checkSession(ownerId);
  }
}
