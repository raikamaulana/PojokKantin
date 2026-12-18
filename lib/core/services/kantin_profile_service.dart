import 'package:flutter/foundation.dart';

import '../models/image_config.dart';
import '../models/kantin_model.dart';
import '../models/kantin_registration_status.dart';
import '../models/user_profile.dart';
import 'auth_service.dart';
import 'image_service.dart';
import 'kantin_service.dart';
import 'profile_service.dart';
import 'storage_service.dart';
import 'supabase_service.dart';

class KantinProfileData {
  final UserProfile profile;
  final KantinModel? kantin;
  const KantinProfileData(this.profile, this.kantin);
}

class KantinProfileService {
  KantinProfileService._();
  static final revision = ValueNotifier<int>(0);

  static void _check(String owner) {
    if (AuthService.currentUser?.id != owner) {
      throw StateError('Sesi pengguna berubah.');
    }
  }

  static Future<KantinProfileData> getProfile(String owner) async {
    _check(owner);
    final profile = await ProfileService.getMyProfile();
    _check(owner);
    if (profile.id != owner || !profile.profileCompleted) {
      throw StateError('Profil tidak sesuai.');
    }
    if (!profile.isPenjual) {
      return KantinProfileData(profile, null);
    }
    final rows = await KantinService.getMyKantins();
    _check(owner);
    final active = rows
        .where(
          (k) =>
              k.ownerId == owner &&
              (k.isApproved || k.status == KantinRegistrationStatus.suspended),
        )
        .toList();
    return KantinProfileData(
      profile,
      active.length == 1 ? active.single : null,
    );
  }

  static int _minutes(String time) {
    final match = RegExp(r'^(\d{2}):(\d{2})(?::\d{2})?$').firstMatch(time);
    if (match == null) {
      throw ArgumentError('Jam tidak valid.');
    }
    final h = int.parse(match.group(1)!);
    final m = int.parse(match.group(2)!);
    if (h > 23 || m > 59) {
      throw ArgumentError('Jam tidak valid.');
    }
    return h * 60 + m;
  }

  static Future<void> update({
    required String owner,
    required KantinModel expected,
    required String nama,
    required String deskripsi,
    required String jamBuka,
    required String jamTutup,
    ProcessedImage? newImage,
    bool removeImage = false,
  }) async {
    if (nama.trim().isEmpty ||
        deskripsi.trim().isEmpty ||
        _minutes(jamBuka) >= _minutes(jamTutup) ||
        (newImage != null && removeImage)) {
      throw ArgumentError('Informasi kantin tidak valid.');
    }
    final data = await getProfile(owner);
    final latest = data.kantin;
    if (latest == null ||
        !latest.isApproved ||
        latest.id != expected.id ||
        latest.ownerId != owner ||
        latest.nama != expected.nama ||
        latest.deskripsi != expected.deskripsi ||
        latest.jamBuka != expected.jamBuka ||
        latest.jamTutup != expected.jamTutup ||
        latest.imageUrl != expected.imageUrl) {
      throw StateError('Data kantin berubah atau tidak dapat diedit.');
    }
    final oldPath = latest.imageUrl;
    String? uploaded;
    try {
      if (newImage != null) {
        uploaded = StorageService.createImagePath(ownerId: owner);
        await StorageService.uploadImage(
          image: newImage,
          type: AppImageType.kantin,
          path: uploaded,
          ownerId: owner,
        );
      }
      _check(owner);
      await SupabaseService.client.rpc(
        'update_kantin',
        params: {
          'p_kantin_id': latest.id,
          'p_nama': nama.trim(),
          'p_deskripsi': deskripsi.trim(),
          'p_jam_buka': jamBuka,
          'p_jam_tutup': jamTutup,
          'p_image_url': removeImage ? null : uploaded ?? oldPath,
        },
      );
      _check(owner);
    } catch (_) {
      if (uploaded != null) {
        await _cleanup(owner, uploaded);
      }
      rethrow;
    }
    if (oldPath != null && (removeImage || uploaded != null)) {
      await _cleanup(owner, oldPath);
    }
    _check(owner);
    revision.value++;
  }

  // Storage policy tetap menjadi perlindungan terakhir terhadap penghapusan
  // foto yang masih direferensikan. Jangan hapus jika pembacaan DB gagal.
  static Future<void> _cleanup(String owner, String path) async {
    try {
      _check(owner);
      final rows = await KantinService.getMyKantins();
      _check(owner);
      if (rows.any((k) => k.imageUrl == path)) {
        return;
      }
      await StorageService.deleteImage(
        type: AppImageType.kantin,
        path: path,
        ownerId: owner,
      );
    } catch (_) {
      debugPrint('[KantinProfile] Cleanup foto belum berhasil.');
    }
  }
}
