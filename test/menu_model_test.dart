import 'package:flutter_test/flutter_test.dart';
import 'package:pojokkantin/core/models/menu_model.dart';

Map<String, dynamic> row({Object harga = '15000.00'}) => {
  'id': 'menu-id',
  'kantin_id': 'kantin-id',
  'nama': 'Nasi ayam',
  'kategori': 'Makanan',
  'deskripsi': null,
  'harga': harga,
  'tersedia': true,
  'image_url': null,
};

void main() {
  test('membaca harga numeric utuh dan kategori dari database', () {
    final menu = MenuModel.fromJson(row());
    expect(menu.harga, 15000);
    expect(menu.kategori, MenuCategory.makanan);
    expect(menu.deskripsi, isEmpty);
    expect(MenuModel.rupiah(menu.harga), 'Rp 15.000');
  });

  test('harga pecahan dan nol ditolak', () {
    expect(
      () => MenuModel.fromJson(row(harga: '15000.50')),
      throwsFormatException,
    );
    expect(() => MenuModel.fromJson(row(harga: 0)), throwsFormatException);
  });

  test('kategori dapat dibaca tanpa membedakan kapitalisasi', () {
    expect(MenuCategory.parse('MINUMAN'), MenuCategory.minuman);
    expect(MenuCategory.parse('minuman'), MenuCategory.minuman);
  });

  test('perubahan detail dapat dideteksi', () {
    final original = MenuModel.fromJson(row());
    expect(original.sameDetails(MenuModel.fromJson(row())), isTrue);
    expect(
      original.sameDetails(MenuModel.fromJson(row(harga: 20000))),
      isFalse,
    );
  });
}
