import 'package:flutter/foundation.dart';

import '../models/kantin_model.dart';
import '../models/kantin_registration_status.dart';
import '../models/user_profile.dart';
import 'auth_service.dart';
import 'kantin_service.dart';
import 'supabase_service.dart';

class KantinReviewData {
  final KantinModel kantin;
  final UserProfile applicant;

  const KantinReviewData(this.kantin, this.applicant);
}

class KantinReviewService {
  KantinReviewService._();

  static final revision = ValueNotifier<int>(0);

  static void checkSession(String owner) {
    if (AuthService.currentUser?.id != owner) {
      throw StateError('Sesi pengguna berubah.');
    }
  }

  static Future<void> _requireAdmin(String owner) async {
    checkSession(owner);
    final profile = await AuthService.getCurrentProfile();
    checkSession(owner);
    if (profile['id'] != owner || profile['role'] != 'admin') {
      throw StateError('Akses admin diperlukan.');
    }
  }

  static Future<List<KantinModel>> getPending(String owner) async {
    await _requireAdmin(owner);
    final rows = await KantinService.getAdminKantins();
    checkSession(owner);
    return rows
        .where((k) => k.status == KantinRegistrationStatus.pending)
        .toList()
      ..sort(
        (a, b) => (a.submittedAt ?? a.createdAt ?? DateTime.utc(1970))
            .compareTo(b.submittedAt ?? b.createdAt ?? DateTime.utc(1970)),
      );
  }

  static Future<KantinReviewData> getDetail(
    String owner,
    String kantinId,
  ) async {
    await _requireAdmin(owner);
    final kantin = await KantinService.getAdminKantinDetail(kantinId);
    checkSession(owner);
    if (kantin == null) {
      throw StateError('Pengajuan tidak ditemukan.');
    }
    final result = await SupabaseService.client.rpc(
      'get_kantin_applicant',
      params: {'p_kantin_id': kantinId},
    );
    checkSession(owner);
    if (result is! List || result.length != 1) {
      throw StateError('Informasi pemohon tidak tersedia.');
    }
    final row = Map<String, dynamic>.from(result.single as Map);
    if (row['user_id'] != kantin.ownerId) {
      throw StateError('Informasi pemohon tidak sesuai.');
    }
    final applicant = UserProfile.fromJson({...row, 'id': row['user_id']});
    return KantinReviewData(kantin, applicant);
  }

  static Future<void> review({
    required String adminId,
    required KantinModel expected,
    required bool approved,
    String? reason,
  }) async {
    final cleanReason = reason?.trim();
    if (!approved && (cleanReason == null || cleanReason.isEmpty)) {
      throw ArgumentError('Alasan penolakan wajib diisi.');
    }
    await _requireAdmin(adminId);
    // Recheck current version before acting; the RPC remains authoritative.
    final latest = await KantinService.getAdminKantinDetail(expected.id);
    checkSession(adminId);
    if (latest == null ||
        latest.status != KantinRegistrationStatus.pending ||
        latest.submittedAt != expected.submittedAt ||
        latest.updatedAt != expected.updatedAt) {
      throw StateError('Pengajuan berubah. Muat ulang sebelum memutuskan.');
    }
    await SupabaseService.client.rpc(
      'review_kantin',
      params: {
        'p_kantin_id': expected.id,
        'p_disetujui': approved,
        'p_alasan': approved ? null : cleanReason,
      },
    );
    checkSession(adminId);
    revision.value++;
  }
}
