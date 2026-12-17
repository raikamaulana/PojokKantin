import 'package:flutter/foundation.dart';

import '../models/image_config.dart';
import '../models/kantin_model.dart';
import '../models/kantin_registration_status.dart';
import 'auth_service.dart';
import 'image_service.dart';
import 'kantin_service.dart';
import 'storage_service.dart';
import 'supabase_service.dart';

class KantinApplicationService {
  KantinApplicationService._();

  static KantinModel? currentApplication(List<KantinModel> rows) {
    final sorted = [...rows]
      ..sort(
        (a, b) =>
            (b.submittedAt ??
                    b.createdAt ??
                    DateTime.fromMillisecondsSinceEpoch(0))
                .compareTo(
                  a.submittedAt ??
                      a.createdAt ??
                      DateTime.fromMillisecondsSinceEpoch(0),
                ),
      );
    for (final k in sorted) {
      if (k.status.occupiesSlot) return k;
    }
    return sorted.isEmpty ? null : sorted.first;
  }

  static Future<String> submit({
    required String nama,
    required String deskripsi,
    required String slotId,
    required String jamBuka,
    required String jamTutup,
    required String ownerId,
    ProcessedImage? image,
    String? existingImagePath,
  }) async {
    void checkSession() {
      if (AuthService.currentUser?.id != ownerId) {
        throw StateError('Sesi pengguna berubah.');
      }
    }

    checkSession();
    final profile = await AuthService.getCurrentProfile();
    checkSession();
    if (profile['id'] != ownerId ||
        profile['role'] != 'user' ||
        profile['profile_completed'] != true) {
      throw StateError('Akun tidak memenuhi syarat pengajuan.');
    }
    final rows = await KantinService.getMyKantins();
    checkSession();
    if (rows.any((k) => k.status.occupiesSlot)) {
      throw StateError('Sudah ada pengajuan atau kantin aktif.');
    }
    final previous = currentApplication(rows);
    if (existingImagePath != null &&
        (previous?.status != KantinRegistrationStatus.rejected ||
            previous?.imageUrl != existingImagePath)) {
      throw StateError('Foto pengajuan lama tidak lagi sesuai.');
    }
    final slots = await KantinService.getSlots();
    checkSession();
    if (!slots.any((s) => s.id == slotId && s.isAvailable)) {
      throw StateError('Slot sudah tidak tersedia.');
    }
    String? uploaded;
    try {
      if (image != null) {
        uploaded = StorageService.createImagePath(ownerId: ownerId);
        await StorageService.uploadImage(
          image: image,
          type: AppImageType.kantin,
          path: uploaded,
          ownerId: ownerId,
        );
      }
      checkSession();
      final result = await SupabaseService.client.rpc(
        'submit_kantin',
        params: {
          'p_nama': nama.trim(),
          'p_deskripsi': deskripsi.trim(),
          'p_slot_id': slotId,
          'p_jam_buka': jamBuka,
          'p_jam_tutup': jamTutup,
          'p_image_url': uploaded ?? existingImagePath,
        },
      );
      checkSession();
      if (result is! String) {
        throw const FormatException('Respons pengajuan tidak valid.');
      }
      final old = previous?.status == KantinRegistrationStatus.rejected
          ? previous?.imageUrl
          : null;
      if (old != null && old != (uploaded ?? existingImagePath)) {
        await _cleanup(old, ownerId);
      }
      return result;
    } catch (_) {
      if (uploaded != null) await _cleanup(uploaded, ownerId);
      rethrow;
    }
  }

  // RLS storage juga menolak penghapusan foto yang masih direferensikan.
  static Future<void> _cleanup(String path, String ownerId) async {
    try {
      if (AuthService.currentUser?.id != ownerId) return;
      final rows = await KantinService.getMyKantins();
      if (AuthService.currentUser?.id != ownerId ||
          rows.any((k) => k.imageUrl == path)) {
        return;
      }
      await StorageService.deleteImage(
        type: AppImageType.kantin,
        path: path,
        ownerId: ownerId,
      );
    } catch (_) {
      debugPrint('Cleanup foto kantin belum berhasil.');
    }
  }
}
