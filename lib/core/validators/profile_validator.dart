class ProfileValidator {
  ProfileValidator._();

  // Validasi nama lengkap.
  static String? validateNama(String? value) {
    final nama = value?.trim() ?? '';

    if (nama.isEmpty) {
      return 'Nama lengkap wajib diisi.';
    }

    return null;
  }

  // Validasi username.
  static String? validateUsername(String? value) {
    final username =
        value?.trim().toLowerCase() ?? '';

    if (username.isEmpty) {
      return 'Username wajib diisi.';
    }

    if (!RegExp(
      r'^[a-z0-9_]{3,30}$',
    ).hasMatch(username)) {
      return 'Gunakan 3–30 huruf, angka, '
          'atau underscore.';
    }

    return null;
  }

  // Validasi nomor HP.
  static String? validateNomorHp(String? value) {
    final nomorHp = value?.trim() ?? '';

    if (nomorHp.isEmpty) {
      return 'Nomor HP wajib diisi.';
    }

    if (!RegExp(
      r'^\+?[0-9]{10,15}$',
    ).hasMatch(nomorHp)) {
      return 'Nomor HP harus berisi 10–15 digit.';
    }

    return null;
  }
}