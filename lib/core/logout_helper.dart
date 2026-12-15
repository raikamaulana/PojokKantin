import 'package:flutter/material.dart';

import 'route_names.dart';
import 'services/auth_service.dart';

class LogoutHelper {
  LogoutHelper._();

  static bool _isLoggingOut = false;

  static Future<void> confirmAndLogout(
    BuildContext context,
  ) async {
    if (_isLoggingOut) return;

    _isLoggingOut = true;

    final navigator = Navigator.of(
      context,
      rootNavigator: true,
    );

    final messenger = ScaffoldMessenger.of(context);

    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            icon: const Icon(Icons.logout_rounded),
            title: const Text('Keluar Akun'),
            content: const Text(
              'Apakah kamu yakin ingin '
              'keluar dari akun Pojok Kantin?',
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(dialogContext, false);
                },
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () {
                  Navigator.pop(dialogContext, true);
                },
                child: const Text('Keluar'),
              ),
            ],
          );
        },
      );

      if (confirmed != true) return;

      await AuthService.signOut();

      if (!navigator.mounted) return;

      navigator.pushNamedAndRemoveUntil(
        AppRoutes.login,
        (route) => false,
      );
    } catch (_) {
      if (messenger.mounted) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'Gagal keluar dari akun. '
              'Silakan coba kembali.',
            ),
          ),
        );
      }
    } finally {
      _isLoggingOut = false;
    }
  }
}