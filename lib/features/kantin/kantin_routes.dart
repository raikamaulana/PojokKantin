import 'package:flutter/material.dart';

import '../../core/route_names.dart';

import 'admin_dashboard_page.dart';
import 'admin_order_monitor_page.dart';
import 'admin_kantin_management_page.dart';
import 'kantin_history_page.dart';
import 'kantin_dashboard_page.dart';
import 'kantin_daftar_page.dart';
import 'kantin_edit_page.dart';
import 'kantin_menunggu_page.dart';
import 'kantin_profil_page.dart';
import 'kantin_status_request_page.dart';
import 'admin_lokasi_page.dart';
import 'admin_pengajuan_page.dart';
import 'admin_pengajuan_detail_page.dart';

class KantinRoutes {
  KantinRoutes._();

  static Map<String, WidgetBuilder> get routes => {
    // Pendaftaran kantin.
    AppRoutes.kantinDaftar: (context) => const KantinDaftarPage(),
    AppRoutes.kantinMenunggu: (context) => const KantinMenungguPage(),

    // Dashboard penjual.
    AppRoutes.kantinDashboard: (context) => const KantinDashboardPage(),
    AppRoutes.kantinProfil: (context) => const KantinProfilPage(),
    AppRoutes.kantinProfilEdit: (context) => const KantinEditPage(),
    AppRoutes.kantinStatusRequests: (context) =>
        const KantinStatusRequestPage(),
    AppRoutes.adminStatusRequests: (context) =>
        const KantinStatusRequestPage(admin: true),

    // Dashboard admin.
    AppRoutes.adminDashboard: (context) => const AdminDashboardPage(),
    AppRoutes.adminOrders: (context) => const AdminOrderMonitorPage(),

    // Pengajuan kantin admin.
    AppRoutes.adminPengajuan: (context) => const AdminPengajuanPage(),
    AppRoutes.adminPengajuanDetail: (context) =>
        const AdminPengajuanDetailPage(),

    // Daftar kantin terdaftar.
    AppRoutes.adminKantin: (context) => const AdminKantinManagementPage(),
    AppRoutes.adminKantinDetail: (context) =>
        const AdminKantinManagementDetailPage(),
    AppRoutes.kantinHistory: (context) => const KantinHistoryPage(),

    // Manajemen zona dan slot kantin.
    AppRoutes.adminLokasi: (context) => const AdminLokasiPage(),
  };
}
