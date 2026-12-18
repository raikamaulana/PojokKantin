class KantinZone {
  final String id;
  final String nama;
  final String? deskripsi;
  final bool isActive;

  const KantinZone({
    required this.id,
    required this.nama,
    required this.deskripsi,
    required this.isActive,
  });

  factory KantinZone.fromJson(Map<String, dynamic> json) => KantinZone(
    id: json['id'] as String,
    nama: json['nama'] as String,
    deskripsi: json['deskripsi'] as String?,
    isActive: json['is_active'] as bool,
  );
}

enum KantinSlotStatus {
  nonaktif('nonaktif', 'Nonaktif'),
  pengajuan('pengajuan', 'Dalam Pengajuan'),
  terisi('terisi', 'Terisi'),
  suspended('suspended', 'Dinonaktifkan Sementara'),
  tersedia('tersedia', 'Tersedia');

  final String value;
  final String label;
  const KantinSlotStatus(this.value, this.label);

  static KantinSlotStatus fromValue(String value) => values.firstWhere(
    (status) => status.value == value,
    orElse: () => throw FormatException('Status slot tidak dikenal: $value'),
  );
}

// Hasil RPC get_kantin_slots; bukan hasil select mentah kantin_slots.
class KantinSlot {
  final String id;
  final String zoneId;
  final String namaZona;
  final int nomor;
  final bool zoneActive;
  final bool slotActive;
  final KantinSlotStatus status;
  final String? kantinId;
  final String? namaKantin;

  const KantinSlot({
    required this.id,
    required this.zoneId,
    required this.namaZona,
    required this.nomor,
    required this.zoneActive,
    required this.slotActive,
    required this.status,
    required this.kantinId,
    required this.namaKantin,
  });

  factory KantinSlot.fromJson(Map<String, dynamic> json) => KantinSlot(
    id: json['slot_id'] as String,
    zoneId: json['zone_id'] as String,
    namaZona: json['nama_zona'] as String,
    nomor: json['nomor'] as int,
    zoneActive: json['zone_active'] as bool,
    slotActive: json['slot_active'] as bool,
    status: KantinSlotStatus.fromValue(json['status_slot'] as String),
    kantinId: json['kantin_id'] as String?,
    namaKantin: json['nama_kantin'] as String?,
  );

  bool get isActive => zoneActive && slotActive;
  bool get isAvailable => isActive && status == KantinSlotStatus.tersedia;
  String get lokasi => '$namaZona, No. $nomor';
}
