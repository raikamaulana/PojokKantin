enum KantinRegistrationStatus {
  pending('pending', 'Menunggu Persetujuan'),
  approved('approved', 'Terdaftar'),
  rejected('rejected', 'Pengajuan Ditolak'),
  suspended('suspended', 'Dinonaktifkan Sementara'),
  archived('archived', 'Berhenti Beroperasi');

  final String value;
  final String label;
  const KantinRegistrationStatus(this.value, this.label);

  static KantinRegistrationStatus fromValue(String value) => values.firstWhere(
    (status) => status.value == value,
    orElse: () => throw FormatException('Status kantin tidak dikenal: $value'),
  );

  bool get occupiesSlot =>
      this == pending || this == approved || this == suspended;
}
