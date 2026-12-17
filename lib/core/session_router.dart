import 'route_names.dart';

class SessionRouter {
  SessionRouter._();

  static String resolve(Map<String, dynamic> profile) {
    final role = profile['role'] as String?;
    final profileCompleted =
        profile['profile_completed'] == true;

    // Admin langsung masuk Dashboard Admin.
    if (role == 'admin') {
      return AppRoutes.adminDashboard;
    }

    // Pastikan role dikenali.
    if (role != 'user' && role != 'penjual') {
      throw StateError('Role pengguna tidak valid.');
    }

    // Pengguna harus melengkapi data diri.
    if (!profileCompleted) {
      return AppRoutes.registerDataDiri;
    }

    // User dan penjual masuk ke Beranda Utama.
    return AppRoutes.home;
  }
}