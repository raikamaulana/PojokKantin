import 'package:flutter/foundation.dart';

import '../models/image_config.dart';
import '../models/kantin_model.dart';
import '../models/menu_model.dart';
import 'auth_service.dart';
import 'image_service.dart';
import 'kantin_profile_service.dart';
import 'storage_service.dart';
import 'supabase_service.dart';

class SellerMenus {
  const SellerMenus(this.kantin, this.menus);
  final KantinModel? kantin;
  final List<MenuModel> menus;
}

class MenuService {
  MenuService._();

  static final revision = ValueNotifier<int>(0);
  static const columns =
      'id,kantin_id,nama,kategori,deskripsi,harga,tersedia,image_url';
  static const maxPrice = 99999999;

  static void _check(String owner) {
    if (AuthService.currentUser?.id != owner) {
      throw StateError('Sesi pengguna berubah.');
    }
  }

  static Future<SellerMenus> getSellerMenus(String owner) async {
    _check(owner);
    final profile = await KantinProfileService.getProfile(owner);
    _check(owner);
    final kantin = profile.kantin;
    if (kantin == null || kantin.ownerId != owner) {
      return const SellerMenus(null, []);
    }
    final rows = await SupabaseService.client
        .from('menus')
        .select(columns)
        .eq('kantin_id', kantin.id)
        .isFilter('deleted_at', null)
        .order('nama');
    _check(owner);
    return SellerMenus(kantin, rows.map(MenuModel.fromJson).toList());
  }

  static Future<SellerMenus> _requireApproved(
    String owner,
    String kantinId,
  ) async {
    final data = await getSellerMenus(owner);
    if (data.kantin?.id != kantinId || data.kantin?.isApproved != true) {
      throw StateError('Kantin tidak dapat mengubah menu.');
    }
    return data;
  }

  static MenuModel _requireMenu(SellerMenus data, MenuModel expected) {
    final matches = data.menus.where((m) => m.id == expected.id);
    if (matches.length != 1 || !matches.single.sameDetails(expected)) {
      throw StateError('Menu berubah. Muat ulang data.');
    }
    return matches.single;
  }

  static Future<void> save({
    required String owner,
    required String kantinId,
    required String nama,
    required MenuCategory kategori,
    required String deskripsi,
    required int harga,
    required bool tersedia,
    MenuModel? expected,
    ProcessedImage? newImage,
    bool removeImage = false,
  }) async {
    if (nama.trim().isEmpty ||
        nama.trim().length > 100 ||
        deskripsi.trim().length > 1000 ||
        harga <= 0 ||
        harga > maxPrice ||
        (newImage != null && removeImage)) {
      throw ArgumentError('Informasi menu tidak valid.');
    }
    final data = await _requireApproved(owner, kantinId);
    final old = expected == null ? null : _requireMenu(data, expected);
    final oldPath = old?.imageUrl;
    String? uploaded;
    try {
      if (newImage != null) {
        uploaded = StorageService.createImagePath(ownerId: owner);
        await StorageService.uploadImage(
          image: newImage,
          type: AppImageType.menu,
          path: uploaded,
          ownerId: owner,
        );
      }
      _check(owner);
      final params = <String, dynamic>{
        'p_nama': nama.trim(),
        'p_kategori': kategori.value,
        'p_deskripsi': deskripsi.trim(),
        'p_harga': harga,
        'p_image_url': removeImage ? null : uploaded ?? oldPath,
      };
      if (old == null) {
        await SupabaseService.client.rpc(
          'create_menu',
          params: {...params, 'p_kantin_id': kantinId, 'p_tersedia': tersedia},
        );
      } else {
        await SupabaseService.client.rpc(
          'update_menu',
          params: {...params, 'p_menu_id': old.id},
        );
      }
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

  static Future<void> setAvailability({
    required String owner,
    required MenuModel menu,
    required bool tersedia,
  }) async {
    final data = await _requireApproved(owner, menu.kantinId);
    final latest = _requireMenu(data, menu);
    if (latest.tersedia != menu.tersedia) {
      throw StateError('Ketersediaan menu berubah. Muat ulang data.');
    }
    _check(owner);
    await SupabaseService.client.rpc(
      'set_menu_availability',
      params: {'p_menu_id': menu.id, 'p_tersedia': tersedia},
    );
    _check(owner);
    revision.value++;
  }

  static Future<void> delete({
    required String owner,
    required MenuModel menu,
  }) async {
    final data = await _requireApproved(owner, menu.kantinId);
    _requireMenu(data, menu);
    _check(owner);
    await SupabaseService.client.rpc(
      'delete_menu',
      params: {'p_menu_id': menu.id},
    );
    _check(owner);
    // Soft delete: foto tetap dipertahankan untuk referensi riwayat.
    revision.value++;
  }

  static Future<void> _cleanup(String owner, String path) async {
    try {
      _check(owner);
      // Jangan menghapus objek jika hasil RPC mutasi tidak pasti.
      // Backend harus mengizinkan penghapusan dan storage policy mengecek ulang.
      final allowed = await SupabaseService.client.rpc(
        'can_delete_image',
        params: {'p_bucket_id': StorageService.menuBucket, 'p_path': path},
      );
      _check(owner);
      if (allowed != true) {
        return;
      }
      await StorageService.deleteImage(
        type: AppImageType.menu,
        path: path,
        ownerId: owner,
      );
    } catch (_) {
      debugPrint('[MenuService] Cleanup foto tertunda.');
    }
  }
}
