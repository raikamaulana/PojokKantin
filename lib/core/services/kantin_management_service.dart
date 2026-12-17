import 'package:flutter/foundation.dart';

import '../models/kantin_model.dart';
import '../models/kantin_registration_status.dart';
import 'auth_service.dart';
import 'kantin_review_service.dart';
import 'kantin_service.dart';
import 'supabase_service.dart';

enum KantinManagementAction { suspend, reactivate, archive }

class KantinManagementData {
  final KantinReviewData detail;
  final int activeOrders;
  final int pendingRefunds;
  final bool canArchive;
  const KantinManagementData(
    this.detail,
    this.activeOrders,
    this.pendingRefunds,
    this.canArchive,
  );
}

class KantinManagementService {
  KantinManagementService._();
  static final revision = ValueNotifier<int>(0);

  static Future<void> _requireAdmin(String owner) async {
    KantinReviewService.checkSession(owner);
    final p = await AuthService.getCurrentProfile();
    KantinReviewService.checkSession(owner);
    if (p['id'] != owner || p['role'] != 'admin') {
      throw StateError('Akses admin diperlukan.');
    }
  }

  static Future<List<KantinModel>> getList(String owner) async {
    await _requireAdmin(owner);
    final rows = await KantinService.getAdminKantins();
    KantinReviewService.checkSession(owner);
    return rows
        .where(
          (k) =>
              k.isApproved ||
              k.status == KantinRegistrationStatus.suspended ||
              k.status == KantinRegistrationStatus.archived,
        )
        .toList()
      ..sort((a, b) => a.nama.toLowerCase().compareTo(b.nama.toLowerCase()));
  }

  static Future<KantinManagementData> getDetail(String owner, String id) async {
    await _requireAdmin(owner);
    final detail = await KantinReviewService.getDetail(owner, id);
    KantinReviewService.checkSession(owner);
    final response = await SupabaseService.client.rpc(
      'get_admin_kantin_summary',
      params: {'p_kantin_id': id},
    );
    KantinReviewService.checkSession(owner);
    final dynamic row = response is List ? response.single : response;
    if (row is! Map ||
        row['kantin_id'] != id ||
        row['status'] != detail.kantin.status.value ||
        row['is_open'] != detail.kantin.isOpen) {
      throw StateError('Data kantin berubah. Muat ulang.');
    }
    return KantinManagementData(
      detail,
      row['active_orders'] as int,
      row['pending_refunds'] as int,
      row['can_archive'] as bool,
    );
  }

  static Future<void> change({
    required String owner,
    required KantinModel expected,
    required KantinManagementAction action,
    String? reason,
  }) async {
    final text = reason?.trim();
    if (action != KantinManagementAction.reactivate &&
        (text == null || text.isEmpty)) {
      throw ArgumentError('Alasan wajib diisi.');
    }
    final latest = await getDetail(owner, expected.id);
    final k = latest.detail.kantin;
    if (k.status != expected.status || k.updatedAt != expected.updatedAt) {
      throw StateError('Data kantin berubah. Muat ulang.');
    }
    final allowed = switch (action) {
      KantinManagementAction.suspend => k.isApproved,
      KantinManagementAction.reactivate =>
        k.status == KantinRegistrationStatus.suspended,
      KantinManagementAction.archive =>
        (k.isApproved || k.status == KantinRegistrationStatus.suspended) &&
            latest.canArchive,
    };
    if (!allowed) {
      throw StateError('Tindakan tidak diizinkan.');
    }
    final rpc = switch (action) {
      KantinManagementAction.suspend => 'suspend_kantin',
      KantinManagementAction.reactivate => 'reactivate_kantin',
      KantinManagementAction.archive => 'archive_kantin',
    };
    KantinReviewService.checkSession(owner);
    await SupabaseService.client.rpc(
      rpc,
      params: {
        'p_kantin_id': k.id,
        if (action != KantinManagementAction.reactivate) 'p_alasan': text,
      },
    );
    KantinReviewService.checkSession(owner);
    revision.value++;
  }
}
