import 'package:flutter/foundation.dart';

import '../models/image_config.dart';
import 'image_service.dart';
import 'storage_service.dart';
import '../models/user_profile.dart';
import '../notifiers/profile_notifier.dart';
import 'auth_service.dart';
import 'supabase_service.dart';

class ProfileService {
  ProfileService._();

  // Mengambil profil pengguna yang sedang login.
  static Future<UserProfile> getMyProfile() async {
    final data = await AuthService.getCurrentProfile();

    return UserProfile.fromJson(data);
  }

  // Menyimpan data diri pengguna.
  static Future<Map<String, dynamic>> completeProfile({
    required String nama,
    required String username,
    required String nomorHp,
    required String identitas,
  }) async {
    final user = AuthService.currentUser;

    if (user == null) {
      throw StateError('Pengguna belum login.');
    }

    return await SupabaseService.client
        .from('profiles')
        .update({
          'nama': nama.trim(),
          'username': username.trim().toLowerCase(),
          'no_hp': nomorHp.trim(),
          'identitas': identitas.trim().toLowerCase(),
        })
        .eq('id', user.id)
        .select()
        .single();
  }
  
  // Memperbarui profil dan foto pengguna.
  static Future<UserProfile> updateProfile({
    required String profileId,
    required String nama,
    required String username,
    required String nomorHp,
    required String identitas,

    ProcessedImage? newImage,
    bool removeImage = false,
  }) async {
    final user = AuthService.currentUser;

    if (user == null || user.id != profileId) {
      throw StateError(
        'Session pengguna tidak sesuai.',
      );
    }

    if (newImage != null && removeImage) {
      throw ArgumentError(
        'Tidak dapat mengganti dan menghapus foto bersamaan.',
      );
    }

    // Ambil kondisi terbaru dari database.
    final currentProfile = await getMyProfile();

    if (currentProfile.id != profileId ||
        AuthService.currentUser?.id != profileId) {
      throw StateError(
        'Session pengguna tidak sesuai.',
      );
    }

    final oldPath = currentProfile.imageUrl;

    String? newPath;

    UserProfile? updatedProfile;

    try {
      // Upload foto baru terlebih dahulu.
      if (newImage != null) {
        newPath = StorageService.createImagePath(
          ownerId: profileId,
        );

        await StorageService.uploadImage(
          image: newImage,
          type: AppImageType.profile,
          path: newPath,
          ownerId: profileId,
        );
      }

      if (AuthService.currentUser?.id != profileId) {
        throw StateError(
          'Session pengguna telah berubah.',
        );
      }

      final updates = <String, dynamic>{
        'nama': nama.trim(),
        'username': username.trim().toLowerCase(),
        'no_hp': nomorHp.trim(),
        'identitas': identitas.trim().toLowerCase(),
      };

      // Jangan mengubah image_url apabila foto
      // tidak diganti atau dihapus.
      if (newPath != null) {
        updates['image_url'] = newPath;
      } else if (removeImage) {
        updates['image_url'] = null;
      }

      final query = SupabaseService.client
          .from('profiles')
          .update(updates)
          .eq('id', profileId);

      // Mencegah perubahan foto menimpa perubahan
      // foto dari perangkat lain secara diam-diam.
      final data = newPath != null || removeImage
          ? await (oldPath == null
                  ? query.isFilter('image_url', null)
                  : query.eq('image_url', oldPath))
              .select()
              .single()
          : await query.select().single();

      updatedProfile = UserProfile.fromJson(data);
    } catch (_) {
      // Bersihkan foto baru apabila proses gagal.
      if (newPath != null) {
        await _deleteUnusedProfileImage(
          path: newPath,
          ownerId: profileId,
        );
      }

      rethrow;
    }

    // Database sudah berhasil diperbarui.
    // Foto lama baru boleh dihapus sekarang.
    if ((newPath != null || removeImage) &&
        oldPath != null &&
        oldPath != updatedProfile.imageUrl) {
      await _deleteUnusedProfileImage(
        path: oldPath,
        ownerId: profileId,
      );
    }

    if (AuthService.currentUser?.id == profileId) {
      ProfileNotifier.notifyChanged();
    }

    return updatedProfile;
  }

  // Membersihkan foto yang tidak lagi direferensikan.
  static Future<void> _deleteUnusedProfileImage({
    required String path,
    required String ownerId,
  }) async {
    try {
      if (AuthService.currentUser?.id != ownerId) {
        return;
      }

      // Periksa kondisi database sebelum menghapus.
      // Penting jika update sebenarnya berhasil,
      // tetapi respons terputus karena jaringan.
      final latestProfile = await getMyProfile();

      if (latestProfile.id != ownerId ||
          latestProfile.imageUrl == path) {
        return;
      }

      await StorageService.deleteImage(
        type: AppImageType.profile,
        path: path,
        ownerId: ownerId,
      );
    } catch (_) {
      // Kegagalan cleanup tidak boleh membatalkan
      // penyimpanan profil yang sudah berhasil.
      debugPrint(
        'Cleanup foto profil belum berhasil.',
      );
    }
  }
}