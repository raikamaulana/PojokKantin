enum ActiveOrderStatus {
  waiting('menunggu', 'Menunggu konfirmasi', 1),
  processing('diproses', 'Pesanan sedang disiapkan', 2),
  ready('siap_diambil', 'Pesanan siap diambil', 3);

  const ActiveOrderStatus(this.value, this.label, this.step);
  final String value, label;
  final int step;

  static ActiveOrderStatus parse(String value) =>
      values.firstWhere((status) => status.value == value);
}

class ActiveOrderModel {
  const ActiveOrderModel({
    required this.id,
    required this.kantinName,
    required this.status,
    required this.pickup,
    required this.total,
    required this.paymentMethod,
    required this.paymentStatus,
  });

  final String id, kantinName, paymentMethod, paymentStatus;
  final ActiveOrderStatus status;
  final DateTime pickup;
  final int total;

  factory ActiveOrderModel.fromJson(Map<String, dynamic> json) {
    final totalValue = num.parse(json['total'].toString());
    if (totalValue < 0 || totalValue != totalValue.round()) {
      throw const FormatException('Total pesanan tidak valid.');
    }
    return ActiveOrderModel(
      id: json['id'] as String,
      kantinName: json['nama_kantin'] as String,
      status: ActiveOrderStatus.parse(json['status'] as String),
      pickup: DateTime.parse(json['jam_ambil'] as String).toUtc(),
      total: totalValue.toInt(),
      paymentMethod: json['metode_pembayaran'] as String,
      paymentStatus: json['status_pembayaran'] as String,
    );
  }

  String get pickupLabel {
    final time = pickup.toUtc().add(const Duration(hours: 7));
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(time.day)}/${two(time.month)}/${time.year} • ${two(time.hour)}:${two(time.minute)} WIB';
  }
}
