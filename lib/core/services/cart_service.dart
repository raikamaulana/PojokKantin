import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/cart_model.dart';
import '../models/catalog_menu.dart';
import 'auth_service.dart';
import 'kantin_service.dart';
import 'menu_catalog_service.dart';

class CartService {
  CartService._();

  static final revision = ValueNotifier<int>(0);
  static Future<void> _queue = Future<void>.value();

  static String _key(String owner) => 'pojok_cart_v1_$owner';

  static void _check(String owner) {
    if (AuthService.currentUser?.id != owner) {
      throw const CartException('Sesi pengguna berubah.');
    }
  }

  // Serialize asynchronous reads and writes within this application.
  // A failing operation must not block the next cart operation.
  static Future<T> _serial<T>(Future<T> Function() action) {
    final result = _queue.then<T>((_) => action());
    _queue = result.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return result;
  }

  static Future<CartData> _read(String owner) async {
    _check(owner);
    final prefs = await SharedPreferences.getInstance();
    _check(owner);
    final raw = prefs.getString(_key(owner));
    if (raw == null) {
      return CartData([]);
    }
    try {
      final data = jsonDecode(raw);
      if (data is! List) {
        throw const FormatException('Keranjang tidak valid.');
      }
      return CartData(
        data.map(
          (row) => CartEntry.fromJson(Map<String, dynamic>.from(row as Map)),
        ),
      );
    } catch (_) {
      throw const CartException(
        'Data keranjang lokal tidak dapat dibaca. Kosongkan keranjang untuk memulai ulang.',
      );
    }
  }

  static Future<void> _write(String owner, CartData cart) async {
    _check(owner);
    final prefs = await SharedPreferences.getInstance();
    _check(owner);
    final saved = await prefs.setString(
      _key(owner),
      jsonEncode(cart.entries.map((e) => e.toJson()).toList()),
    );
    _check(owner);
    if (!saved) {
      throw const CartException('Keranjang gagal disimpan.');
    }
    revision.value++;
  }

  static Future<CartData> read(String owner) => _serial(() => _read(owner));

  static Future<CatalogMenu> _live(String owner, String menuId) async {
    _check(owner);
    final item = await MenuCatalogService.getDetail(menuId);
    _check(owner);
    if (item == null || !item.canOrder) {
      throw const CartException('Menu atau kantin tidak tersedia saat ini.');
    }
    if (item.kantin.ownerId == owner) {
      throw const CartException(
        'Kamu tidak dapat memesan menu kantin sendiri.',
      );
    }
    return item;
  }

  static Future<void> add({
    required String owner,
    required CatalogMenu expected,
    required int quantity,
  }) => _serial(() async {
    final item = await _live(owner, expected.menu.id);
    if (item.menu.harga != expected.menu.harga ||
        item.kantin.id != expected.kantin.id) {
      throw const CartException(
        'Harga atau informasi menu berubah. Muat ulang detail.',
      );
    }
    final cart = await _read(owner);
    final next = cart.add(item, quantity);
    await _write(owner, next);
  });

  static Future<void> changeQuantity(String owner, String menuId, int delta) =>
      _serial(() async {
        final cart = await _read(owner);
        final matches = cart.entries.where((e) => e.menuId == menuId);
        if (matches.isEmpty) {
          throw const CartException('Menu tidak lagi berada di keranjang.');
        }
        final entry = matches.first;
        final quantity = entry.jumlah + delta;
        if (delta > 0) {
          final current = await _live(owner, menuId);
          if (current.menu.harga != entry.harga ||
              current.kantin.id != entry.kantinId) {
            throw const CartException(
              'Harga berubah. Konfirmasi harga terbaru dahulu.',
            );
          }
        }
        await _write(owner, cart.setQuantity(menuId, quantity));
      });

  static Future<void> remove(String owner, String menuId) => _serial(() async {
    final cart = await _read(owner);
    await _write(owner, cart.remove(menuId));
  });

  static Future<void> clear(String owner) =>
      _serial(() => _write(owner, CartData([])));

  static Future<void> acceptPrice(
    String owner,
    String menuId,
    int expectedPrice,
  ) => _serial(() async {
    final cart = await _read(owner);
    final matches = cart.entries.where((e) => e.menuId == menuId);
    if (matches.isEmpty) {
      throw const CartException('Menu tidak lagi berada di keranjang.');
    }
    final current = await _live(owner, menuId);
    if (current.menu.harga != expectedPrice ||
        current.kantin.id != matches.first.kantinId) {
      throw const CartException(
        'Harga atau kantin berubah. Muat ulang keranjang.',
      );
    }
    await _write(
      owner,
      CartData(
        cart.entries.map(
          (e) =>
              e.menuId == menuId ? CartEntry.fromCatalog(current, e.jumlah) : e,
        ),
      ),
    );
  });

  static Future<CartReview> review(String owner, {String? kantinId}) =>
      _serial(() async {
        final saved = await _read(owner);
        final cart = kantinId == null ? saved : saved.forKantin(kantinId);
        if (cart.entries.isEmpty) {
          return CartReview(owner: owner, cart: cart, lines: []);
        }
        final kantins = await KantinService.getApprovedKantins();
        _check(owner);
        final ids = cart.kantinIds;
        final selected = kantins.where((k) => ids.contains(k.id)).toList();
        final menus = await MenuCatalogService.getMenus(selected);
        _check(owner);
        final byId = {for (final item in menus) item.menu.id: item};
        return CartReview(
          owner: owner,
          cart: cart,
          closedKantinIds: selected
              .where((kantin) => !kantin.isOperationallyOpen)
              .map((kantin) => kantin.id)
              .toSet(),
          lines: cart.entries.map((e) {
            final item = byId[e.menuId];
            return CartLine(
              e,
              item?.kantin.id == e.kantinId ? item : null,
              owner,
            );
          }),
        );
      });
}
