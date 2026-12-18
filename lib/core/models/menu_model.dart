enum MenuCategory {
  makanan('makanan', 'Makanan'),
  minuman('minuman', 'Minuman');

  const MenuCategory(this.value, this.label);
  final String value;
  final String label;

  static MenuCategory parse(String value) => MenuCategory.values.firstWhere(
    (c) => c.value.toLowerCase() == value.toLowerCase(),
  );
}

class MenuModel {
  const MenuModel({
    required this.id,
    required this.kantinId,
    required this.nama,
    required this.kategori,
    required this.deskripsi,
    required this.harga,
    required this.tersedia,
    this.imageUrl,
  });

  final String id, kantinId, nama, deskripsi;
  final MenuCategory kategori;
  final int harga;
  final bool tersedia;
  final String? imageUrl;

  factory MenuModel.fromJson(Map<String, dynamic> json) {
    final price = num.parse(json['harga'].toString());
    if (!price.isFinite || price != price.roundToDouble() || price <= 0) {
      throw const FormatException('Harga menu tidak valid.');
    }
    return MenuModel(
      id: json['id'] as String,
      kantinId: json['kantin_id'] as String,
      nama: json['nama'] as String,
      kategori: MenuCategory.parse(json['kategori'] as String),
      deskripsi: json['deskripsi'] as String? ?? '',
      harga: price.toInt(),
      tersedia: json['tersedia'] as bool,
      imageUrl: json['image_url'] as String?,
    );
  }

  bool sameDetails(MenuModel other) =>
      id == other.id &&
      kantinId == other.kantinId &&
      nama == other.nama &&
      kategori == other.kategori &&
      deskripsi == other.deskripsi &&
      harga == other.harga &&
      imageUrl == other.imageUrl;

  static String rupiah(int amount) =>
      'Rp ${amount.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')}';
}
