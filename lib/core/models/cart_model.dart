import 'catalog_menu.dart';

class CartException implements Exception {
  const CartException(this.message);
  final String message;

  @override
  String toString() => message;
}

class CartEntry {
  const CartEntry({
    required this.menuId,
    required this.kantinId,
    required this.kantinName,
    required this.nama,
    required this.harga,
    required this.jumlah,
    this.imageUrl,
  });

  static const maxQuantity = 99;
  final String menuId, kantinId, kantinName, nama;
  final int harga, jumlah;
  final String? imageUrl;

  factory CartEntry.fromCatalog(CatalogMenu item, int quantity) {
    return CartEntry(
      menuId: item.menu.id,
      kantinId: item.kantin.id,
      kantinName: item.kantin.nama,
      nama: item.menu.nama,
      harga: item.menu.harga,
      jumlah: quantity,
      imageUrl: item.menu.imageUrl,
    );
  }

  factory CartEntry.fromJson(Map<String, dynamic> json) {
    final entry = CartEntry(
      menuId: json['menu_id'] as String,
      kantinId: json['kantin_id'] as String,
      kantinName: json['kantin_name'] as String,
      nama: json['nama'] as String,
      harga: json['harga'] as int,
      jumlah: json['jumlah'] as int,
      imageUrl: json['image_url'] as String?,
    );
    if (entry.menuId.isEmpty ||
        entry.kantinId.isEmpty ||
        entry.harga <= 0 ||
        entry.jumlah < 1 ||
        entry.jumlah > maxQuantity) {
      throw const FormatException('Isi keranjang tidak valid.');
    }
    return entry;
  }

  Map<String, dynamic> toJson() => {
    'menu_id': menuId,
    'kantin_id': kantinId,
    'kantin_name': kantinName,
    'nama': nama,
    'harga': harga,
    'jumlah': jumlah,
    'image_url': imageUrl,
  };

  CartEntry withQuantity(int quantity) => CartEntry(
    menuId: menuId,
    kantinId: kantinId,
    kantinName: kantinName,
    nama: nama,
    harga: harga,
    jumlah: quantity,
    imageUrl: imageUrl,
  );
}

class CartData {
  CartData(Iterable<CartEntry> entries) : entries = List.unmodifiable(entries) {
    final ids = <String>{};
    for (final entry in this.entries) {
      if (entry.menuId.isEmpty ||
          entry.kantinId.isEmpty ||
          entry.harga <= 0 ||
          entry.jumlah < 1 ||
          entry.jumlah > CartEntry.maxQuantity ||
          !ids.add(entry.menuId)) {
        throw const FormatException('Keranjang tidak valid.');
      }
    }
  }

  final List<CartEntry> entries;
  Set<String> get kantinIds => entries.map((e) => e.kantinId).toSet();

  CartData forKantin(String kantinId) =>
      CartData(entries.where((e) => e.kantinId == kantinId));
  int get itemCount => entries.fold(0, (sum, e) => sum + e.jumlah);

  int quantityFor(String menuId) {
    for (final entry in entries) {
      if (entry.menuId == menuId) {
        return entry.jumlah;
      }
    }
    return 0;
  }

  CartData add(CatalogMenu item, int quantity) {
    if (quantity < 1 || quantity > CartEntry.maxQuantity) {
      throw const CartException('Jumlah menu tidak valid.');
    }
    if (!item.canOrder) {
      throw const CartException('Menu tidak dapat dipesan saat ini.');
    }
    final next = entries.toList();
    final index = next.indexWhere((e) => e.menuId == item.menu.id);
    if (index == -1) {
      next.add(CartEntry.fromCatalog(item, quantity));
    } else {
      if (next[index].kantinId != item.kantin.id) {
        throw const CartException(
          'Informasi kantin berubah. Hapus menu lama dahulu.',
        );
      }
      if (next[index].harga != item.menu.harga) {
        throw const CartException(
          'Harga menu di keranjang berubah. Konfirmasi harga terbaru di keranjang dahulu.',
        );
      }
      final total = next[index].jumlah + quantity;
      if (total > CartEntry.maxQuantity) {
        throw const CartException('Maksimal 99 porsi untuk satu menu.');
      }
      next[index] = CartEntry.fromCatalog(item, total);
    }
    return CartData(next);
  }

  CartData remove(String menuId) =>
      CartData(entries.where((e) => e.menuId != menuId));

  CartData setQuantity(String menuId, int quantity) {
    if (quantity < 1 || quantity > CartEntry.maxQuantity) {
      throw const CartException('Jumlah menu tidak valid.');
    }
    if (!entries.any((e) => e.menuId == menuId)) {
      throw const CartException('Menu tidak lagi berada di keranjang.');
    }
    return CartData(
      entries.map((e) => e.menuId == menuId ? e.withQuantity(quantity) : e),
    );
  }
}

class CartLine {
  const CartLine(this.saved, this.current, this.owner);
  final CartEntry saved;
  final CatalogMenu? current;
  final String owner;

  bool get available {
    final item = current;
    return item != null &&
        item.kantin.id == saved.kantinId &&
        item.menu.id == saved.menuId &&
        item.kantin.ownerId != owner &&
        item.canOrder;
  }

  bool get priceChanged =>
      current != null && current!.menu.harga != saved.harga;
  int get unitPrice => current?.menu.harga ?? saved.harga;
  int get subtotal => unitPrice * saved.jumlah;

  String? get issue {
    final item = current;
    if (item == null) {
      return 'Menu sudah tidak tersedia di katalog.';
    }
    if (item.kantin.id != saved.kantinId || item.menu.id != saved.menuId) {
      return 'Informasi menu berubah. Hapus menu dan tambahkan kembali.';
    }
    if (item.kantin.ownerId == owner) {
      return 'Tidak dapat memesan dari kantin sendiri.';
    }
    if (!item.kantin.isOperationallyOpen) {
      return 'Kantin Tutup';
    }
    if (!item.canOrder) {
      return item.availabilityLabel;
    }
    if (priceChanged) {
      return 'Harga berubah. Konfirmasi harga terbaru.';
    }
    return null;
  }
}

/// A single checkout group. Invalid lines block only this kantin.
class CartGroup {
  CartGroup({
    required this.kantinId,
    required Iterable<CartLine> lines,
    bool kantinClosed = false,
  }) : lines = List.unmodifiable(lines),
       _kantinClosed = kantinClosed {
    if (kantinId.isEmpty ||
        this.lines.isEmpty ||
        this.lines.any((line) => line.saved.kantinId != kantinId)) {
      throw const CartException('Kelompok keranjang tidak valid.');
    }
  }

  final String kantinId;
  final List<CartLine> lines;
  final bool _kantinClosed;

  bool get isKantinClosed =>
      _kantinClosed ||
      lines.any((line) {
        final item = line.current;
        return item != null &&
            item.kantin.id == kantinId &&
            !item.kantin.isOperationallyOpen;
      });

  String? get checkoutIssue {
    if (isKantinClosed) {
      return 'Kantin Tutup';
    }
    if (lines.any((line) => line.priceChanged)) {
      return 'Periksa menu atau harga';
    }
    if (lines.any((line) => !line.available)) {
      return 'Menu tidak dapat dipesan';
    }
    return null;
  }

  String get kantinName {
    for (final line in lines) {
      final item = line.current;
      if (item != null && item.kantin.id == kantinId) {
        return item.kantin.nama;
      }
    }
    return lines.first.saved.kantinName;
  }

  int get itemCount => lines.fold(0, (sum, line) => sum + line.saved.jumlah);
  bool get canCheckout =>
      !isKantinClosed &&
      lines.every((line) => line.available && !line.priceChanged);
  int get total => lines.fold(0, (sum, line) => sum + line.subtotal);
}

class CartReview {
  CartReview({
    required this.owner,
    required this.cart,
    required Iterable<CartLine> lines,
    Set<String> closedKantinIds = const {},
    Set<String> pendingKantinIds = const {},
  }) : lines = List.unmodifiable(lines),
       pendingKantinIds = Set.unmodifiable(pendingKantinIds) {
    final byKantin = <String, List<CartLine>>{};
    for (final line in this.lines) {
      byKantin.putIfAbsent(line.saved.kantinId, () => []).add(line);
    }
    groups = List.unmodifiable(
      byKantin.entries.map(
        (entry) => CartGroup(
          kantinId: entry.key,
          lines: entry.value,
          kantinClosed: closedKantinIds.contains(entry.key),
        ),
      ),
    );
  }

  final String owner;
  final CartData cart;
  final List<CartLine> lines;
  late final List<CartGroup> groups;
  final Set<String> pendingKantinIds;

  CartGroup? groupFor(String kantinId) {
    for (final group in groups) {
      if (group.kantinId == kantinId) {
        return group;
      }
    }
    return null;
  }

  int get total => groups.fold(0, (sum, group) => sum + group.total);
}
