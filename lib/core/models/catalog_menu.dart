import 'kantin_model.dart';
import 'menu_model.dart';

enum CatalogSort {
  recommended('Rekomendasi'),
  newest('Terbaru'),
  cheapest('Harga Terendah'),
  expensive('Harga Tertinggi');

  const CatalogSort(this.label);
  final String label;
}

class CatalogMenu {
  const CatalogMenu({
    required this.menu,
    required this.kantin,
    required this.createdAt,
  });

  final MenuModel menu;
  final KantinModel kantin;
  final DateTime? createdAt;

  bool get canOrder => kantin.isOperationallyOpen && menu.tersedia;

  String get availabilityLabel {
    if (!menu.tersedia) {
      return 'Tidak tersedia';
    }
    if (!kantin.isOperationallyOpen) {
      return 'Kantin tutup';
    }
    return 'Tersedia';
  }

  // Identical public listings are represented once; no database row is deleted.
  // Different prices, descriptions, photos, availability, or kantins remain separate.
  static List<CatalogMenu> distinct(List<CatalogMenu> rows) {
    final byId = <String, CatalogMenu>{};
    for (final item in rows) {
      byId[item.menu.id] = item;
    }
    final ordered = byId.values.toList()
      ..sort((a, b) {
        final first = a.createdAt;
        final second = b.createdAt;
        if (first != null && second != null) {
          final date = first.compareTo(second);
          if (date != 0) {
            return date;
          }
        } else if (first != null) {
          return -1;
        } else if (second != null) {
          return 1;
        }
        return a.menu.id.compareTo(b.menu.id);
      });
    final signatures =
        <(String, String, MenuCategory, String, int, bool, String?)>{};
    final result = <CatalogMenu>[];
    for (final item in ordered) {
      final menu = item.menu;
      final signature = (
        menu.kantinId,
        menu.nama.trim().toLowerCase(),
        menu.kategori,
        menu.deskripsi.trim(),
        menu.harga,
        menu.tersedia,
        menu.imageUrl,
      );
      if (signatures.add(signature)) {
        result.add(item);
      }
    }
    return result;
  }

  static List<CatalogMenu> filter(
    List<CatalogMenu> rows, {
    String query = '',
    MenuCategory? category,
    CatalogSort sort = CatalogSort.recommended,
  }) {
    final keyword = query.trim().toLowerCase();
    final result = distinct(rows).where((item) {
      final m = item.menu;
      return (category == null || m.kategori == category) &&
          '${m.nama} ${m.deskripsi} ${item.kantin.nama} ${item.kantin.lokasi}'
              .toLowerCase()
              .contains(keyword);
    }).toList();
    result.sort((a, b) {
      int cmp;
      switch (sort) {
        case CatalogSort.recommended:
          cmp = (b.canOrder ? 1 : 0).compareTo(a.canOrder ? 1 : 0);
          if (cmp == 0) {
            cmp = (b.menu.tersedia ? 1 : 0).compareTo(a.menu.tersedia ? 1 : 0);
          }
          if (cmp == 0) {
            cmp = _byNewest(a, b);
          }
          break;
        case CatalogSort.newest:
          cmp = _byNewest(a, b);
          break;
        case CatalogSort.cheapest:
          cmp = a.menu.harga.compareTo(b.menu.harga);
          break;
        case CatalogSort.expensive:
          cmp = b.menu.harga.compareTo(a.menu.harga);
          break;
      }
      if (cmp != 0) {
        return cmp;
      }
      cmp = a.menu.nama.toLowerCase().compareTo(b.menu.nama.toLowerCase());
      return cmp == 0 ? a.menu.id.compareTo(b.menu.id) : cmp;
    });
    return result;
  }

  static int _byNewest(CatalogMenu a, CatalogMenu b) {
    final first = a.createdAt;
    final second = b.createdAt;
    if (first == null) {
      return second == null ? 0 : 1;
    }
    if (second == null) {
      return -1;
    }
    return second.compareTo(first);
  }
}
