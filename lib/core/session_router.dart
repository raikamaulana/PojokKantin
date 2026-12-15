import 'route_names.dart';

class SessionRouter {
  SessionRouter._();

  static String resolve(Map<String, dynamic> profile) {
    final role = profile['role'] as String?;
    final profileCompleted =
        profile['profile_completed'] == true;

    // Admin tidak wajib melengkapi profil pembeli.
    if (role == 'admin') {
      return AppRoutes.adminPengajuan;
    }

    // Pastikan role dikenali.
    if (role != 'user' && role != 'penjual') {
      throw StateError('Role pengguna tidak valid.');
    }

    // Pengguna harus melengkapi data diri.
    if (!profileCompleted) {
      return AppRoutes.registerDataDiri;
    }

    // Tentukan halaman berdasarkan role.
    if (role == 'penjual') {
      return AppRoutes.kantinDashboard;
    }

    return AppRoutes.home;
  }
}