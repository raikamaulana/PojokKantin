import '../shared/protected_route.dart';
import 'route_guard.dart';
import 'package:flutter/material.dart';
import 'route_names.dart';

import '../features/notification/notification_page.dart';
import '../features/auth/auth_routes.dart';
import '../features/kantin/kantin_routes.dart';
import '../features/menu/menu_routes.dart';
import '../features/pesanan/pesanan_routes.dart';

class AppRouter {
  AppRouter._();

  static Map<String, WidgetBuilder> get routes {
    final allRoutes = <String, WidgetBuilder>{
      // Pusat Notifikasi semua role.
      AppRoutes.notifications: (context) => const NotificationPage(),

      // Ahmad — Auth & Profil
      ...AuthRoutes.routes,

      // Dandy — Kantin & Admin
      ...KantinRoutes.routes,

      // Raika — Menu & Beranda
      ...MenuRoutes.routes,

      // Sukma — Pesanan
      ...PesananRoutes.routes,
    };

    return allRoutes.map(
      (routeName, builder) {
        if (RouteGuard.publicRoutes.contains(routeName)) {
          return MapEntry(routeName, builder);
        }

        return MapEntry(
          routeName,
          (BuildContext context) => ProtectedRoute(
            routeName: routeName,
            pageBuilder: builder,
          ),
        );
      },
    );
  }
}
