import 'package:flutter_test/flutter_test.dart';
import 'package:pojokkantin/core/models/catalog_menu.dart';
import 'package:pojokkantin/core/models/kantin_model.dart';
import 'package:pojokkantin/core/models/kantin_registration_status.dart';
import 'package:pojokkantin/core/models/menu_model.dart';

CatalogMenu item(
  String id,
  String name,
  int price, {
  bool available = true,
  bool open = true,
  MenuCategory category = MenuCategory.makanan,
  int day = 1,
  String kantinId = 'k1',
  String description = '',
  String? photo,
}) {
  return CatalogMenu(
    menu: MenuModel(
      id: id,
      kantinId: kantinId,
      nama: name,
      kategori: category,
      deskripsi: description,
      harga: price,
      imageUrl: photo,
      tersedia: available,
    ),
    kantin: KantinModel(
      id: kantinId,
      ownerId: 'owner',
      slotId: null,
      nama: 'Kantin Kampus',
      deskripsi: '',
      jamBuka: null,
      jamTutup: null,
      status: KantinRegistrationStatus.approved,
      isOpen: open,
      imageUrl: null,
    ),
    createdAt: DateTime.utc(2026, 1, day),
  );
}

void main() {
  final rows = [
    item('1', 'Nasi Ayam', 15000, day: 2),
    item('2', 'Es Teh', 4000, category: MenuCategory.minuman, day: 3),
    item('3', 'Nasi Goreng', 12000, available: false, day: 4),
    item('4', 'Kopi', 10000, open: false, category: MenuCategory.minuman),
  ];

  test('kategori dan pencarian dapat dikombinasikan', () {
    final result = CatalogMenu.filter(
      rows,
      query: 'NASI',
      category: MenuCategory.makanan,
    );
    expect(result.map((m) => m.menu.id), ['1', '3']);
    expect(CatalogMenu.filter(rows, query: 'Kantin Kampus').length, 4);
  });

  test('rekomendasi memprioritaskan menu yang dapat dipesan', () {
    expect(CatalogMenu.filter(rows).map((m) => m.menu.id), [
      '2',
      '1',
      '4',
      '3',
    ]);
  });

  test('harga dan tanggal diurutkan tanpa data dummy', () {
    expect(
      CatalogMenu.filter(
        rows,
        sort: CatalogSort.cheapest,
      ).map((m) => m.menu.id),
      ['2', '4', '3', '1'],
    );
    expect(
      CatalogMenu.filter(
        rows,
        sort: CatalogSort.expensive,
      ).map((m) => m.menu.id),
      ['1', '3', '4', '2'],
    );
    expect(
      CatalogMenu.filter(rows, sort: CatalogSort.newest).first.menu.id,
      '3',
    );
  });

  test('ID yang sama tidak dirender dua kali', () {
    expect(CatalogMenu.filter([rows.first, rows.first]).length, 1);
  });

  test('entri publik identik memilih ID tertua secara deterministik', () {
    final first = item('a', 'Ayam Geprek', 18000, day: 1);
    final duplicate = item('b', ' ayam geprek ', 18000, day: 2);
    expect(CatalogMenu.filter([duplicate, first]).single.menu.id, 'a');
    expect(CatalogMenu.filter([first, duplicate]).single.menu.id, 'a');
  });

  test(
    'menu yang berbeda harga, deskripsi, foto, status, atau kantin tetap terpisah',
    () {
      final variants = [
        item('a', 'Ayam Geprek', 18000),
        item('b', 'Ayam Geprek', 19000),
        item('c', 'Ayam Geprek', 18000, description: 'Paket nasi'),
        item('d', 'Ayam Geprek', 18000, photo: 'owner/a.jpg'),
        item('e', 'Ayam Geprek', 18000, available: false),
        item('f', 'Ayam Geprek', 18000, kantinId: 'k2'),
      ];
      expect(CatalogMenu.filter(variants).length, variants.length);
    },
  );

  test('menu habis dan kantin tutup tidak dapat dipesan', () {
    expect(rows[0].canOrder, isTrue);
    expect(rows[2].canOrder, isFalse);
    expect(rows[3].canOrder, isFalse);
    expect(rows[2].availabilityLabel, 'Tidak tersedia');
    expect(rows[3].availabilityLabel, 'Kantin tutup');
  });
}
