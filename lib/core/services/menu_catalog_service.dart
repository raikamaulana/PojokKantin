import '../models/catalog_menu.dart';
import '../models/kantin_model.dart';
import '../models/menu_model.dart';
import 'auth_service.dart';
import 'kantin_service.dart';
import 'supabase_service.dart';

class MenuCatalogService {
  MenuCatalogService._();

  // Keep column selection explicit; no access to orders or buyer data.
  static const columns =
      'id,kantin_id,nama,kategori,deskripsi,harga,tersedia,image_url,created_at';

  static String _owner() {
    final owner = AuthService.currentUser?.id;
    if (owner == null) {
      throw StateError('Pengguna belum login.');
    }
    return owner;
  }

  static void _check(String owner) {
    if (AuthService.currentUser?.id != owner) {
      throw StateError('Sesi pengguna berubah.');
    }
  }

  static CatalogMenu _parse(Map<String, dynamic> row, KantinModel kantin) {
    final value = row['created_at'] as String?;
    return CatalogMenu(
      menu: MenuModel.fromJson(row),
      kantin: kantin,
      createdAt: value == null ? null : DateTime.parse(value),
    );
  }

  static Future<List<CatalogMenu>> getMenus(List<KantinModel> kantins) async {
    final owner = _owner();
    final approved = {
      for (final k in kantins)
        if (k.isApproved) k.id: k,
    };
    if (approved.isEmpty) {
      return [];
    }
    final ids = approved.keys.toList();
    final result = <String, CatalogMenu>{};
    const batchSize = 30;
    const pageSize = 100;
    for (var start = 0; start < ids.length; start += batchSize) {
      final end = start + batchSize < ids.length
          ? start + batchSize
          : ids.length;
      final batch = ids.sublist(start, end);
      // Pagination by ID is deterministic and avoids an unbounded request.
      String? after;
      while (true) {
        _check(owner);
        var query = SupabaseService.client
            .from('menus')
            .select(columns)
            .inFilter('kantin_id', batch)
            .isFilter('deleted_at', null);
        if (after != null) {
          query = query.gt('id', after);
        }
        final rows = await query.order('id').limit(pageSize);
        _check(owner);
        if (rows.isEmpty) {
          break;
        }
        for (final row in rows) {
          final kantin = approved[row['kantin_id']];
          if (kantin != null) {
            final item = _parse(row, kantin);
            result[item.menu.id] = item;
          }
        }
        final next = rows.last['id'] as String;
        if (next == after) {
          throw StateError('Paginasi katalog tidak valid.');
        }
        after = next;
      }
    }
    return result.values.toList();
  }

  static Future<CatalogMenu?> getDetail(String menuId) async {
    final owner = _owner();
    final row = await SupabaseService.client
        .from('menus')
        .select(columns)
        .eq('id', menuId)
        .isFilter('deleted_at', null)
        .maybeSingle();
    _check(owner);
    if (row == null) {
      return null;
    }
    final kantins = await KantinService.getApprovedKantins();
    _check(owner);
    for (final kantin in kantins) {
      if (kantin.id == row['kantin_id'] && kantin.isApproved) {
        return _parse(row, kantin);
      }
    }
    return null;
  }
}
