import 'route_names.dart';

class RouteGuard {
  RouteGuard._();

  // Halaman yang dapat dibuka tanpa login.
  static const Set<String> publicRoutes = {
    AppRoutes.splash,
    AppRoutes.onboarding,
    AppRoutes.login,
    AppRoutes.register,
  };

  // Halaman pembeli yang dapat diakses
  // oleh user maupun penjual.
  static const Set<String> buyerRoutes = {
    AppRoutes.home,
    AppRoutes.kantinMenuList,
    AppRoutes.menuDetail,
    AppRoutes.keranjang,
    AppRoutes.checkout,
    AppRoutes.pesanan,
    AppRoutes.pesananDetail,
    AppRoutes.kantinHistory,
    AppRoutes.kantinStatusRequests,
  };

  // Halaman pengajuan kantin khusus role user.
  static const Set<String> registrationRoutes = {
    AppRoutes.kantinDaftar,
    AppRoutes.kantinMenunggu,
  };

  // Halaman khusus penjual.
  static const Set<String> sellerRoutes = {
    AppRoutes.kantinDashboard,
    AppRoutes.kantinProfil,
    AppRoutes.kantinProfilEdit,
    AppRoutes.kantinMenu,
    AppRoutes.kantinMenuTambah,
    AppRoutes.kantinMenuEdit,
    AppRoutes.kantinPesanan,
    AppRoutes.kantinPesananDetail,
    AppRoutes.kantinMenunggu,
  };

  // Halaman khusus admin.
  static const Set<String> adminRoutes = {
    AppRoutes.adminDashboard,
    AppRoutes.adminPengajuan,
    AppRoutes.adminPengajuanDetail,
    AppRoutes.adminKantin,
    AppRoutes.adminLokasi,
    AppRoutes.adminKantinDetail,
    AppRoutes.adminStatusRequests,
    AppRoutes.adminOrders,
  };

  // Halaman profil bersama.
  static const Set<String> profileRoutes = {
    AppRoutes.profil,
    AppRoutes.profilEdit,
    AppRoutes.notifications,
  };

  static bool canAccess(String routeName, Map<String, dynamic> profile) {
    if (publicRoutes.contains(routeName)) {
      return true;
    }

    final role = profile['role'];
    final completed = profile['profile_completed'] == true;

    if (role != 'user' && role != 'penjual' && role != 'admin') {
      return false;
    }

    // Halaman pengisian data diri.
    if (routeName == AppRoutes.registerDataDiri) {
      return role != 'admin' && !completed;
    }

    // Profil belum lengkap tidak boleh
    // mengakses fitur utama, kecuali admin.
    if (role != 'admin' && !completed) {
      return false;
    }

    if (profileRoutes.contains(routeName)) {
      return true;
    }

    switch (role) {
      case 'user':
        return buyerRoutes.contains(routeName) ||
            registrationRoutes.contains(routeName);

      case 'penjual':
        return buyerRoutes.contains(routeName) ||
            sellerRoutes.contains(routeName);

      case 'admin':
        return adminRoutes.contains(routeName);

      default:
        return false;
    }
  }
}
