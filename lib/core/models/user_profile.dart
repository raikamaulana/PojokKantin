class UserProfile {
  final String id;
  final String nama;
  final String email;
  final String? username;
  final String? npm;
  final String? nomorHp;
  final String? identitas;
  final String role;
  final String? imageUrl;
  final bool profileCompleted;

  const UserProfile({
    required this.id,
    required this.nama,
    required this.email,
    required this.username,
    required this.npm,
    required this.nomorHp,
    required this.identitas,
    required this.role,
    required this.imageUrl,
    required this.profileCompleted,
  });

  // Mengubah respons Supabase menjadi objek profil.
  factory UserProfile.fromJson(
    Map<String, dynamic> json,
  ) {
    return UserProfile(
      id: json['id'] as String,
      nama: json['nama'] as String? ?? '',
      email: json['email'] as String? ?? '',
      username: json['username'] as String?,
      npm: json['npm'] as String?,
      nomorHp: json['no_hp'] as String?,
      identitas: json['identitas'] as String?,
      role: json['role'] as String,
      imageUrl: json['image_url'] as String?,
      profileCompleted:
          json['profile_completed'] == true,
    );
  }

  bool get isMahasiswa =>
      identitas == 'mahasiswa';

  bool get isPenjual =>
      role == 'penjual';

  bool get isAdmin =>
      role == 'admin';

  String get displayName {
    if (nama.trim().isEmpty) {
      return isAdmin
          ? 'Administrator'
          : 'Pengguna';
    }

    return nama;
  }

  String get identityLabel {
    switch (identitas) {
      case 'mahasiswa':
        return 'Mahasiswa';

      case 'dosen':
        return 'Dosen';

      case 'staf':
        return 'Staf';

      case 'umum':
        return 'Umum';

      default:
        return 'Belum diisi';
    }
  }

  String get roleLabel {
    switch (role) {
      case 'admin':
        return 'Admin';

      case 'penjual':
        return 'Penjual';

      case 'user':
        return 'Pembeli';

      default:
        return 'Tidak diketahui';
    }
  }
}