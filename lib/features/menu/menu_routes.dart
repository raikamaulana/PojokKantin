import 'package:flutter/material.dart';

import '../../core/route_names.dart';
import 'edit_menu_page.dart';
import 'home_page.dart';
import 'kantin_menu_list_page.dart';
import 'kelola_menu_page.dart';
import 'menu_detail_page.dart';
import 'tambah_menu_page.dart';

class MenuRoutes {
  MenuRoutes._();

  static Map<String, WidgetBuilder> get routes => {
    AppRoutes.home: (context) => const HomePage(),
    AppRoutes.kantinMenuList: (context) {
      final kantinId = ModalRoute.of(context)?.settings.arguments as String?;
      return KantinMenuListPage(kantinId: kantinId);
    },
    AppRoutes.menuDetail: (context) {
      final id = ModalRoute.of(context)?.settings.arguments;
      if (id is! String || id.trim().isEmpty) {
        return Scaffold(
          appBar: AppBar(title: const Text('Detail Menu')),
          body: const Center(child: Text('Menu tidak ditemukan.')),
        );
      }
      return MenuDetailPage(menuId: id);
    },
    AppRoutes.kantinMenu: (context) => const KelolaMenuPage(),
    AppRoutes.kantinMenuTambah: (context) => const TambahMenuPage(),
    AppRoutes.kantinMenuEdit: (context) {
      final id = ModalRoute.of(context)?.settings.arguments;
      if (id is! String || id.trim().isEmpty) {
        return Scaffold(
          appBar: AppBar(title: const Text('Edit Menu')),
          body: const Center(child: Text('Menu tidak ditemukan.')),
        );
      }
      return EditMenuPage(menuId: id);
    },
  };
}
