
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../models/image_config.dart';
import 'auth_service.dart';
import 'image_service.dart';
import 'supabase_service.dart';

class StorageService {
  StorageService._();

  static final _uuid = Uuid();

  static const String profileBucket = 'profile-images';
  static const String kantinBucket = 'kantin-images';
  static const String menuBucket = 'menu-images';

  // Menentukan bucket sesuai jenis gambar.
  static String bucketFor(AppImageType type) {
    switch (type) {
      case AppImageType.profile:
        return profileBucket;

      case AppImageType.kantin:
        return kantinBucket;

      case AppImageType.menu:
        return menuBucket;
    }
  }

  // Menghasilkan path unik berdasarkan akun aktif.
  static String createImagePath({
    required String ownerId,
  }) {
    if (AuthService.currentUser?.id != ownerId) {
      throw StateError('Session pengguna tidak sesuai.');
    }

    return '$ownerId/${_uuid.v4()}.jpg';
  }

  // Upload hasil ImageService.
  static Future<void> uploadImage({
    required ProcessedImage image,
    required AppImageType type,
    required String path,
    required String ownerId,
  }) async {
    if (AuthService.currentUser?.id != ownerId ||
        !path.startsWith('$ownerId/')) {
      throw StateError('Session pengguna tidak sesuai.');
    }

    final config = ImageConfig.forType(type);

    if (image.bytes.isEmpty ||
        image.sizeBytes > config.maxBytes) {
      throw StateError('Ukuran gambar tidak valid.');
    }

    await SupabaseService.client.storage
        .from(bucketFor(type))
        .uploadBinary(
          path,
          image.bytes,
          fileOptions: const FileOptions(
            contentType: 'image/jpeg',
            cacheControl: '3600',
            upsert: false,
          ),
        );
  }

  // Membuat URL sementara untuk foto profil private.
  static Future<String> getProfileSignedUrl(
    String path,
  ) async {
    return await SupabaseService.client.storage
        .from(profileBucket)
        .createSignedUrl(path, 900);
  }

  // URL foto kantin atau menu yang bersifat public.
  static String getPublicImageUrl({
    required AppImageType type,
    required String path,
  }) {
    if (type == AppImageType.profile) {
      throw ArgumentError(
        'Foto profil harus menggunakan signed URL.',
      );
    }

    return SupabaseService.client.storage
        .from(bucketFor(type))
        .getPublicUrl(path);
  }

  // Menghapus gambar yang tidak lagi digunakan.
  static Future<void> deleteImage({
    required AppImageType type,
    required String path,
    required String ownerId,
  }) async {
    if (AuthService.currentUser?.id != ownerId ||
        !path.startsWith('$ownerId/')) {
      throw StateError('Session pengguna tidak sesuai.');
    }

    await SupabaseService.client.storage
        .from(bucketFor(type))
        .remove([path]);
  }
}
