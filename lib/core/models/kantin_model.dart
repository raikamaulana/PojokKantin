import 'kantin_location.dart';
import 'kantin_registration_status.dart';

class KantinModel {
  final String id;
  final String ownerId;
  final String? slotId;
  final String nama;
  final String deskripsi;
  final String? jamBuka;
  final String? jamTutup;
  final KantinRegistrationStatus status;
  final bool isOpen;
  final String? imageUrl;
  final String? namaZona;
  final int? nomor;
  final String? alasanPenolakan;
  final String? alasanSuspend;
  final String? alasanArsip;
  final DateTime? submittedAt;
  final DateTime? reviewedAt;
  final DateTime? suspendedAt;
  final DateTime? archivedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const KantinModel({
    required this.id,
    required this.ownerId,
    required this.slotId,
    required this.nama,
    required this.deskripsi,
    required this.jamBuka,
    required this.jamTutup,
    required this.status,
    required this.isOpen,
    required this.imageUrl,
    this.namaZona,
    this.nomor,
    this.alasanPenolakan,
    this.alasanSuspend,
    this.alasanArsip,
    this.submittedAt,
    this.reviewedAt,
    this.suspendedAt,
    this.archivedAt,
    this.createdAt,
    this.updatedAt,
  });

  // Public select, owner RPC dan admin RPC punya kolom berbeda.
  // Kolom administratif yang tidak tersedia tetap null.
  factory KantinModel.fromJson(Map<String, dynamic> json, {KantinSlot? slot}) {
    DateTime? date(String key) {
      final value = json[key] as String?;
      return value == null ? null : DateTime.parse(value);
    }

    return KantinModel(
      id: json['id'] as String,
      ownerId: json['owner_id'] as String,
      slotId: json['slot_id'] as String?,
      nama: json['nama'] as String,
      deskripsi: json['deskripsi'] as String? ?? '',
      jamBuka: json['jam_buka'] as String?,
      jamTutup: json['jam_tutup'] as String?,
      status: KantinRegistrationStatus.fromValue(json['status'] as String),
      isOpen: json['is_open'] as bool,
      imageUrl: json['image_url'] as String?,
      namaZona: json['nama_zona'] as String? ?? slot?.namaZona,
      nomor: json['nomor'] as int? ?? slot?.nomor,
      alasanPenolakan: json['alasan_penolakan'] as String?,
      alasanSuspend: json['alasan_suspend'] as String?,
      alasanArsip: json['alasan_arsip'] as String?,
      submittedAt: date('submitted_at'),
      reviewedAt: date('reviewed_at'),
      suspendedAt: date('suspended_at'),
      archivedAt: date('archived_at'),
      createdAt: date('created_at'),
      updatedAt: date('updated_at'),
    );
  }

  bool get isApproved => status == KantinRegistrationStatus.approved;
  bool get isOperationallyOpen => isApproved && isOpen;
  String get operationalLabel => isOperationallyOpen ? 'Buka' : 'Tutup';
  String get lokasi => namaZona != null && nomor != null
      ? '$namaZona, No. $nomor'
      : 'Lokasi belum tersedia';
  String get jamOperasional =>
      '${_formatTime(jamBuka)} - ${_formatTime(jamTutup)}';

  static String _formatTime(String? value) {
    if (value == null) return '--:--';
    final parts = value.split(':');
    return parts.length >= 2 ? '${parts[0]}:${parts[1]}' : value;
  }
}
