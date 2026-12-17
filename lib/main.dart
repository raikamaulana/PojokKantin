import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/config/supabase_config.dart';
import 'core/auth_session_listener.dart';
import 'package:flutter/foundation.dart';
import 'features/auth/splash_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/route_names.dart';
import 'core/routes.dart';
import 'core/theme.dart';


Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setEnabledSystemUIMode(
    SystemUiMode.edgeToEdge,
  );

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      systemNavigationBarColor: Colors.white,

      systemNavigationBarDividerColor:
          Colors.transparent,

      systemNavigationBarIconBrightness:
          Brightness.dark,

      systemNavigationBarContrastEnforced: false,
    ),
  );

  // Simpan URL callback sebelum SDK memprosesnya.
  if (kIsWeb) {
    SplashPage.startupUri = Uri.base;
  }

  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.publishableKey,
  );

  debugPrint('Supabase berhasil diinisialisasi.');
  AuthSessionListener.start();
  runApp(const PojokKantinApp());
}

class PojokKantinApp extends StatelessWidget {
  const PojokKantinApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: AuthSessionListener.navigatorKey,
      title: 'Pojok Kantin',
      debugShowCheckedModeBanner: false,
      // Tema global Pojok Kantin
      theme: AppTheme.lightTheme,
      // Halaman pertama saat aplikasi dibuka
      initialRoute: AppRoutes.splash,
      // Pastikan startup hanya membuat satu initial route.
      onGenerateInitialRoutes: (_) {
        return [
          MaterialPageRoute<void>(
            settings: const RouteSettings(
              name: AppRoutes.splash,
            ),
            builder: AppRouter.routes[AppRoutes.splash]!,
          ),
        ];
      },
      // Gabungan 26 route dari seluruh anggota
      routes: AppRouter.routes,
    );
  }
}
