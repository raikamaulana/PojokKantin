import 'package:flutter_test/flutter_test.dart';
import 'package:pojokkantin/core/models/cart_model.dart';
import 'package:pojokkantin/core/models/catalog_menu.dart';
import 'package:pojokkantin/core/models/kantin_model.dart';
import 'package:pojokkantin/core/models/kantin_registration_status.dart';
import 'package:pojokkantin/core/models/menu_model.dart';
import 'package:pojokkantin/core/models/order_draft.dart';

CatalogMenu fixture({
  String id = 'm1',
  String kantinId = 'k1',
  int price = 15000,
  bool available = true,
  bool open = true,
  String owner = 'seller',
}) => CatalogMenu(
  menu: MenuModel(
    id: id,
    kantinId: kantinId,
    nama: 'Nasi Ayam',
    kategori: MenuCategory.makanan,
    deskripsi: '',
    harga: price,
    tersedia: available,
  ),
  kantin: KantinModel(
    id: kantinId,
    ownerId: owner,
    slotId: null,
    nama: 'Kantin Kampus',
    deskripsi: '',
    jamBuka: null,
    jamTutup: null,
    status: KantinRegistrationStatus.approved,
    isOpen: open,
    imageUrl: null,
  ),
  createdAt: null,
);

void main() {
  test('menu sama digabung dan jumlahnya dijumlahkan', () {
    final item = fixture();
    final cart = CartData([]).add(item, 2).add(item, 3);
    expect(cart.entries.length, 1);
    expect(cart.itemCount, 5);
    expect(cart.entries.first.harga, 15000);
  });

  test('menu dari kantin lain tidak mengganti isi keranjang', () {
    final cart = CartData([]).add(fixture(), 2);
    final other = fixture(id: 'm2', kantinId: 'k2');
    final multi = cart.add(other, 1).add(fixture(id: 'm3'), 3);
    expect(multi.kantinIds, {'k1', 'k2'});
    expect(multi.forKantin('k1').itemCount, 5);
    expect(multi.forKantin('k2').itemCount, 1);
    expect(multi.itemCount, 6);
    expect(cart.itemCount, 2);
    expect(multi.remove('m2').kantinIds, {'k1'});
    expect(multi.setQuantity('m2', 4).forKantin('k1').itemCount, 5);
    expect(
      () => multi.add(fixture(id: 'm2', kantinId: 'k3'), 1),
      throwsA(isA<CartException>()),
    );
  });

  test('data multi-kantin dan data lama kompatibel dengan JSON v1', () {
    final multi = CartData(
      [],
    ).add(fixture(), 2).add(fixture(id: 'm2', kantinId: 'k2'), 1);
    final restored = CartData(
      multi.entries.map((entry) => CartEntry.fromJson(entry.toJson())),
    );
    expect(restored.kantinIds, {'k1', 'k2'});
    expect(restored.forKantin('k1').itemCount, 2);
    expect(restored.forKantin('k2').itemCount, 1);
  });

  test('harga berbeda tidak mengubah isi keranjang tanpa konfirmasi', () {
    final cart = CartData([]).add(fixture(), 2);
    expect(
      () => cart.add(fixture(price: 16000), 1),
      throwsA(isA<CartException>()),
    );
    expect(cart.entries.single.harga, 15000);
    expect(cart.itemCount, 2);
  });

  test('menu tutup atau tidak tersedia ditolak', () {
    expect(
      () => CartData([]).add(fixture(open: false), 1),
      throwsA(isA<CartException>()),
    );
    expect(
      () => CartData([]).add(fixture(available: false), 1),
      throwsA(isA<CartException>()),
    );
  });

  test('batas jumlah dan penghapusan', () {
    final cart = CartData([]).add(fixture(), 99);
    expect(() => cart.add(fixture(), 1), throwsA(isA<CartException>()));
    expect(() => cart.setQuantity('m1', 0), throwsA(isA<CartException>()));
    expect(cart.setQuantity('m1', 2).itemCount, 2);
    expect(cart.remove('m1').entries, isEmpty);
  });

  test('data lokal dapat diserialisasi tanpa data pembayaran', () {
    final entry = CartEntry.fromCatalog(fixture(), 2);
    final copy = CartEntry.fromJson(entry.toJson());
    expect(copy.menuId, entry.menuId);
    expect(copy.jumlah, 2);
    expect(copy.harga, 15000);
  });

  test(
    'draft menghitung ulang dan memblokir harga berubah/menu hilang/self-order',
    () {
      final item = fixture();
      final cart = CartData([]).add(item, 2);
      final entry = cart.entries.single;
      CartReview review(CatalogMenu? live) => CartReview(
        owner: 'buyer',
        cart: cart,
        lines: [CartLine(entry, live, 'buyer')],
      );
      expect(OrderDraft.fromReview(review(item), 'k1').estimatedTotal, 30000);
      expect(review(fixture(price: 16000)).total, 32000);
      expect(
        () => OrderDraft.fromReview(review(fixture(price: 16000)), 'k1'),
        throwsA(isA<CartException>()),
      );
      expect(review(null).groupFor('k1')!.canCheckout, isFalse);
      expect(review(fixture(open: false)).groupFor('k1')!.canCheckout, isFalse);
      expect(
        review(fixture(owner: 'buyer')).groupFor('k1')!.canCheckout,
        isFalse,
      );
    },
  );

  test('checkout hanya memilih kantin tujuan dan blokir kantin bermasalah', () {
    final a = fixture();
    final b = fixture(id: 'm2', kantinId: 'k2', price: 5000);
    final c = fixture(id: 'm3', price: 10000);
    final cart = CartData([]).add(a, 2).add(b, 3).add(c, 1);
    final review = CartReview(
      owner: 'buyer',
      cart: cart,
      lines: [
        CartLine(cart.entries[0], a, 'buyer'),
        CartLine(
          cart.entries[1],
          fixture(id: 'm2', kantinId: 'k2', price: 6000),
          'buyer',
        ),
        CartLine(cart.entries[2], c, 'buyer'),
      ],
    );
    expect(review.groups.length, 2);
    expect(review.total, 58000);
    expect(review.groupFor('k1')!.canCheckout, isTrue);
    expect(review.groupFor('k2')!.canCheckout, isFalse);
    final draft = OrderDraft.fromReview(review, 'k1');
    expect(draft.kantinId, 'k1');
    expect(draft.lines.map((line) => line.saved.menuId), ['m1', 'm3']);
    expect(draft.estimatedTotal, 40000);
    expect(
      () => OrderDraft.fromReview(review, 'k2'),
      throwsA(isA<CartException>()),
    );
    expect(
      () => OrderDraft.fromReview(review, 'missing'),
      throwsA(isA<CartException>()),
    );
    expect(cart.entries.length, 3); // Preview does not consume the cart.
  });

  test('kantin tutup tidak memblokir kantin lain', () {
    final a = fixture();
    final b = fixture(id: 'm2', kantinId: 'k2');
    final cart = CartData([]).add(a, 1).add(b, 1);
    final review = CartReview(
      owner: 'buyer',
      cart: cart,
      lines: [
        CartLine(cart.entries[0], fixture(open: false), 'buyer'),
        CartLine(cart.entries[1], b, 'buyer'),
      ],
    );
    expect(review.groupFor('k1')!.canCheckout, isFalse);
    expect(OrderDraft.fromReview(review, 'k2').estimatedTotal, 15000);
  });

  test(
    'menu hilang tetap dihitung berdasarkan harga terakhir, hanya grupnya diblokir',
    () {
      final a = fixture();
      final b = fixture(id: 'm2', kantinId: 'k2', price: 5000);
      final cart = CartData([]).add(a, 1).add(b, 2);
      final review = CartReview(
        owner: 'buyer',
        cart: cart,
        lines: [
          CartLine(cart.entries[0], null, 'buyer'),
          CartLine(cart.entries[1], b, 'buyer'),
        ],
      );
      expect(review.total, 25000);
      expect(review.groupFor('k1')!.canCheckout, isFalse);
      expect(review.groupFor('k2')!.canCheckout, isTrue);
    },
  );

  test('jumlah lokal menu mengikuti tambah, kurang, hapus dan restore', () {
    final cart = CartData(
      [],
    ).add(fixture(), 2).add(fixture(id: 'm2', kantinId: 'k2'), 3);
    expect(cart.quantityFor('m1'), 2);
    expect(cart.quantityFor('m2'), 3);
    expect(cart.quantityFor('missing'), 0);
    expect(cart.setQuantity('m1', 1).quantityFor('m1'), 1);
    expect(cart.remove('m1').quantityFor('m1'), 0);
    final restored = CartData(
      cart.entries.map((entry) => CartEntry.fromJson(entry.toJson())),
    );
    expect(restored.itemCount, 5);
    expect(restored.kantinIds.length, 2);
    expect(restored.quantityFor('m1'), 2);
  });

  test('pesan checkout sesuai kondisi dan kantin tutup diprioritaskan', () {
    final item = fixture();
    final cart = CartData([]).add(item, 2);
    CartGroup group(CatalogMenu? live, {bool closed = false}) {
      return CartReview(
        owner: 'buyer',
        cart: cart,
        lines: [CartLine(cart.entries.single, live, 'buyer')],
        closedKantinIds: closed ? {'k1'} : {},
      ).groupFor('k1')!;
    }

    expect(group(item).checkoutIssue, isNull);
    expect(
      group(fixture(price: 16000)).checkoutIssue,
      'Periksa menu atau harga',
    );
    expect(
      group(fixture(open: false, price: 16000)).checkoutIssue,
      'Kantin Tutup',
    );
    expect(
      group(fixture(open: false, available: false)).lines.single.issue,
      'Kantin Tutup',
    );
    expect(group(null, closed: true).checkoutIssue, 'Kantin Tutup');
    expect(group(item, closed: true).canCheckout, isFalse);
    expect(group(null).checkoutIssue, 'Menu tidak dapat dipesan');
    expect(
      group(fixture(available: false)).checkoutIssue,
      'Menu tidak dapat dipesan',
    );
  });
}
