enum BuyerOrderStatus {
  waiting('menunggu', 'Menunggu konfirmasi'),
  processing('diproses', 'Sedang diproses'),
  ready('siap_diambil', 'Siap diambil'),
  completed('selesai', 'Selesai'),
  cancelled('dibatalkan', 'Dibatalkan');

  const BuyerOrderStatus(this.value, this.label);
  final String value, label;
  static BuyerOrderStatus parse(String value) =>
      values.firstWhere((item) => item.value == value);
}

enum BuyerPaymentStatus {
  unpaid('belum_lunas', 'Belum lunas'),
  paid('lunas', 'Lunas'),
  refundPending('menunggu_refund', 'Menunggu pengembalian dana'),
  refunded('refunded', 'Dana dikembalikan');

  const BuyerPaymentStatus(this.value, this.label);
  final String value, label;
  static BuyerPaymentStatus parse(String value) =>
      values.firstWhere((item) => item.value == value);
}

enum BuyerOrderFilter {
  all('Semua'),
  active('Aktif'),
  completed('Selesai'),
  cancelled('Dibatalkan');

  const BuyerOrderFilter(this.label);
  final String label;
}

class BuyerOrder {
  const BuyerOrder({
    required this.id,
    required this.kantinName,
    required this.status,
    required this.payment,
    required this.paymentMethod,
    required this.total,
    required this.created,
    this.pickup,
    this.processedAt,
    this.readyAt,
    this.completedAt,
    this.cancelledAt,
    this.paidAt,
    this.refundedAt,
    this.reason,
    this.note,
    this.cancelledByBuyer = false,
  });
  final String id, kantinName, paymentMethod;
  final BuyerOrderStatus status;
  final BuyerPaymentStatus payment;
  final int total;
  final DateTime created;
  final DateTime? pickup,
      processedAt,
      readyAt,
      completedAt,
      cancelledAt,
      paidAt,
      refundedAt;
  final String? reason, note;
  final bool cancelledByBuyer;

  String get shortId => id.length > 8 ? id.substring(0, 8).toUpperCase() : id;
  bool get pendingRefund =>
      status == BuyerOrderStatus.cancelled &&
      payment == BuyerPaymentStatus.refundPending;
  bool get isActive =>
      status == BuyerOrderStatus.waiting ||
      status == BuyerOrderStatus.processing ||
      status == BuyerOrderStatus.ready ||
      pendingRefund;
  bool get canCancel => status == BuyerOrderStatus.waiting;
  bool get canPickup => status == BuyerOrderStatus.ready;
  String get methodLabel => paymentMethod == 'tunai'
      ? 'Tunai'
      : paymentMethod == 'transfer'
      ? 'Transfer'
      : paymentMethod;
  String get displayStatus => pendingRefund ? 'Menunggu refund' : status.label;

  static DateTime? _date(Object? raw) =>
      raw == null ? null : DateTime.parse(raw as String).toUtc();

  static int amount(Object? raw) {
    final value = num.parse(raw.toString());
    if (!value.isFinite || value < 0 || value != value.round()) {
      throw const FormatException('Nominal pesanan tidak valid.');
    }
    return value.toInt();
  }

  factory BuyerOrder.fromJson(Map<String, dynamic> row) {
    final name = row['nama_kantin'] as String?;
    return BuyerOrder(
      id: row['id'] as String,
      kantinName: name == null || name.trim().isEmpty ? 'Kantin' : name,
      status: BuyerOrderStatus.parse(row['status'] as String),
      payment: BuyerPaymentStatus.parse(row['status_pembayaran'] as String),
      paymentMethod: row['metode_pembayaran'] as String,
      total: amount(row['total']),
      created: _date(row['created_at'])!,
      pickup: _date(row['jam_ambil']),
      processedAt: _date(row['processed_at']),
      readyAt: _date(row['ready_at']),
      completedAt: _date(row['completed_at']),
      cancelledAt: _date(row['cancelled_at']),
      paidAt: _date(row['paid_at']),
      refundedAt: _date(row['refunded_at']),
      reason: row['alasan_pembatalan'] as String?,
      note: row['catatan_pesanan'] as String?,
      cancelledByBuyer:
          row['cancelled_by'] != null && row['cancelled_by'] == row['buyer_id'],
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

  List<BuyerOrderEvent> get timeline {
    final events = [
      BuyerOrderEvent('Pesanan dibuat', created),
      if (processedAt != null)
        BuyerOrderEvent('Pesanan diterima', processedAt!),
      if (readyAt != null) BuyerOrderEvent('Siap diambil', readyAt!),
      if (paidAt != null) BuyerOrderEvent('Pembayaran diterima', paidAt!),
      if (completedAt != null) BuyerOrderEvent('Pesanan selesai', completedAt!),
      if (cancelledAt != null)
        BuyerOrderEvent('Pesanan dibatalkan', cancelledAt!),
      if (refundedAt != null) BuyerOrderEvent('Dana dikembalikan', refundedAt!),
    ];
    // Stable tie-breaking for timestamps equal to each other.
    final indexed = events.indexed.toList()
      ..sort((a, b) {
        final byDate = a.$2.at.compareTo(b.$2.at);
        return byDate == 0 ? a.$1.compareTo(b.$1) : byDate;
      });
    return indexed.map((e) => e.$2).toList(growable: false);
  }
}

class BuyerOrderEvent {
  const BuyerOrderEvent(this.label, this.at);
  final String label;
  final DateTime at;
}

class BuyerOrderItem {
  const BuyerOrderItem(this.name, this.quantity, this.unitPrice, this.subtotal);
  final String name;
  final int quantity, unitPrice, subtotal;

  factory BuyerOrderItem.fromJson(Map<String, dynamic> row) {
    final quantity = row['jumlah'] as int;
    final price = BuyerOrder.amount(row['harga_satuan']);
    return BuyerOrderItem(
      row['nama_menu'] as String,
      quantity,
      price,
      row['subtotal'] == null
          ? quantity * price
          : BuyerOrder.amount(row['subtotal']),
    );
  }
}

class BuyerOrderDetail {
  const BuyerOrderDetail(this.order, this.items);
  final BuyerOrder order;
  final List<BuyerOrderItem> items;
}

class BuyerOrderPage {
  const BuyerOrderPage(this.orders, this.hasMore);
  final List<BuyerOrder> orders;
  final bool hasMore;
}
