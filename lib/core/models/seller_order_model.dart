enum SellerOrderStatus {
  waiting('menunggu', 'Menunggu ACC'),
  processing('diproses', 'Sedang diproses'),
  ready('siap_diambil', 'Siap diambil'),
  completed('selesai', 'Selesai'),
  cancelled('dibatalkan', 'Dibatalkan');

  const SellerOrderStatus(this.value, this.label);
  final String value, label;

  static SellerOrderStatus parse(String value) =>
      values.firstWhere((item) => item.value == value);

  bool get active => this == waiting || this == processing || this == ready;
}

enum SellerOrderAction { accept, ready, pay, finish, cancel, refund }

class SellerKantinScope {
  const SellerKantinScope({
    required this.id,
    required this.name,
    required this.status,
  });
  final String id, name, status;
  bool get canManage => status == 'approved' || status == 'suspended';

  factory SellerKantinScope.fromJson(Map<String, dynamic> json) =>
      SellerKantinScope(
        id: json['id'] as String,
        name: json['nama'] as String,
        status: json['status'] as String,
      );
}

class SellerOrder {
  const SellerOrder({
    required this.id,
    required this.kantinId,
    required this.kantinName,
    required this.status,
    required this.payment,
    required this.paymentMethod,
    required this.total,
    required this.created,
    this.pickup,
    this.processed,
    this.readyAt,
    this.completed,
    this.cancelled,
    this.paid,
    this.refunded,
    this.reason,
    this.note,
  });

  final String id, kantinId, kantinName, payment, paymentMethod;
  final SellerOrderStatus status;
  final int total;
  final DateTime created;
  final DateTime? pickup,
      processed,
      readyAt,
      completed,
      cancelled,
      paid,
      refunded;
  final String? reason, note;

  bool get pendingRefund =>
      status == SellerOrderStatus.cancelled && payment == 'menunggu_refund';
  String get shortId => id.length > 8 ? id.substring(0, 8).toUpperCase() : id;
  String get methodLabel => switch (paymentMethod) {
    'tunai' => 'Tunai',
    'transfer' => 'Transfer',
    _ => paymentMethod,
  };
  String get paymentLabel => switch (payment) {
    'belum_lunas' => 'Belum lunas',
    'lunas' => 'Lunas',
    'menunggu_refund' => 'Menunggu refund',
    'refunded' => 'Dana dikembalikan',
    _ => payment,
  };

  List<SellerOrderAction> actions({required bool canManage}) {
    if (!canManage) {
      return const [];
    }
    return [
      if (status == SellerOrderStatus.waiting) SellerOrderAction.accept,
      if (status == SellerOrderStatus.processing) SellerOrderAction.ready,
      if (status == SellerOrderStatus.ready && payment == 'belum_lunas')
        SellerOrderAction.pay,
      if (status == SellerOrderStatus.ready && payment == 'lunas')
        SellerOrderAction.finish,
      if (status.active) SellerOrderAction.cancel,
      if (pendingRefund) SellerOrderAction.refund,
    ];
  }

  static DateTime? _date(Object? value) =>
      value == null ? null : DateTime.parse(value as String).toUtc();

  static int rupiahValue(Object? value) {
    final result = num.parse(value.toString());
    if (!result.isFinite || result < 0 || result != result.round()) {
      throw const FormatException('Nominal pesanan tidak valid.');
    }
    return result.toInt();
  }

  factory SellerOrder.fromJson(
    Map<String, dynamic> row,
    SellerKantinScope scope,
  ) {
    if (row['kantin_id'] != scope.id) {
      throw const FormatException('Kantin tidak sesuai.');
    }
    final name = row['nama_kantin'] as String?;
    return SellerOrder(
      id: row['id'] as String,
      kantinId: scope.id,
      kantinName: name == null || name.trim().isEmpty ? scope.name : name,
      status: SellerOrderStatus.parse(row['status'] as String),
      payment: row['status_pembayaran'] as String,
      paymentMethod: row['metode_pembayaran'] as String,
      total: rupiahValue(row['total']),
      created: _date(row['created_at'])!,
      pickup: _date(row['jam_ambil']),
      processed: _date(row['processed_at']),
      readyAt: _date(row['ready_at']),
      completed: _date(row['completed_at']),
      cancelled: _date(row['cancelled_at']),
      paid: _date(row['paid_at']),
      refunded: _date(row['refunded_at']),
      reason: row['alasan_pembatalan'] as String?,
      note: row['catatan_pesanan'] as String?,
    );
  }

  static String wib(DateTime? value) {
    if (value == null) {
      return 'Tidak tersedia';
    }
    final t = value.toUtc().add(const Duration(hours: 7));
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(t.day)}/${two(t.month)}/${t.year} • ${two(t.hour)}:${two(t.minute)} WIB';
  }
}

class SellerOrderItem {
  const SellerOrderItem(
    this.name,
    this.quantity,
    this.unitPrice,
    this.subtotal,
  );
  final String name;
  final int quantity, unitPrice, subtotal;
  factory SellerOrderItem.fromJson(Map<String, dynamic> row) {
    final qty = row['jumlah'] as int;
    final price = SellerOrder.rupiahValue(row['harga_satuan']);
    return SellerOrderItem(
      row['nama_menu'] as String,
      qty,
      price,
      row['subtotal'] == null
          ? price * qty
          : SellerOrder.rupiahValue(row['subtotal']),
    );
  }
}

class SellerOrderBuyer {
  const SellerOrderBuyer(this.name, this.username, this.identity, this.phone);
  final String? name, username, identity, phone;
  factory SellerOrderBuyer.fromJson(Map<String, dynamic> row) =>
      SellerOrderBuyer(
        row['nama'] as String?,
        row['username'] as String?,
        row['identitas'] as String?,
        row['can_contact'] == true ? row['no_hp'] as String? : null,
      );
}

class SellerOrderDetail {
  const SellerOrderDetail(
    this.order,
    this.scope,
    this.items,
    this.buyer,
    this.buyerFailed,
  );
  final SellerOrder order;
  final SellerKantinScope scope;
  final List<SellerOrderItem> items;
  final SellerOrderBuyer? buyer;
  final bool buyerFailed;
}
