
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/theme.dart';

enum AppPhotoSource {
  camera,
  gallery,
  google,
}

class ImagePickerSheet {
  ImagePickerSheet._();

  static Future<AppPhotoSource?> show(
    BuildContext context, {
    bool showGoogleOption = false,
  }) {
    return showModalBottomSheet<AppPhotoSource>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      backgroundColor: Colors.white,

      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(28),
        ),
      ),

      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);

        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                20, 0, 20, 20,
              ),

              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Pilih Foto',
                    style: theme.textTheme.titleLarge
                        ?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 8),

                  const Text(
                    'Pilih sumber gambar yang ingin digunakan.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 13,
                    ),
                  ),

                  const SizedBox(height: 24),

                  if (!kIsWeb) ...[
                    _sourceCard(
                      icon: Icons.camera_alt_outlined,
                      title: 'Kamera',
                      subtitle: 'Ambil foto baru',
                      onTap: () {
                        Navigator.pop(
                          sheetContext,
                          AppPhotoSource.camera,
                        );
                      },
                    ),

                    const SizedBox(height: 12),
                  ],

                  _sourceCard(
                    icon: Icons.photo_library_outlined,
                    title: 'Galeri',
                    subtitle:
                        'Pilih gambar dari perangkat',
                    onTap: () {
                      Navigator.pop(
                        sheetContext,
                        AppPhotoSource.gallery,
                      );
                    },
                  ),
                  if (showGoogleOption) ...[
                    const SizedBox(height: 12),

                    _sourceCard(
                      icon: Icons.account_circle_outlined,
                      title: 'Gunakan Foto Google',
                      subtitle: 'Ambil foto dari akun Google',

                      onTap: () {
                        Navigator.pop(
                          sheetContext,
                          AppPhotoSource.google,
                        );
                      },
                    ),
                  ],

                  const SizedBox(height: 20),

                  SizedBox(
                    width: double.infinity,
                    child: TextButton(
                      onPressed: () {
                        Navigator.pop(sheetContext);
                      },
                      child: const Text('Batal'),
                    ),
                  ),
                ],
              ),
            ),
          )
        );
      },
    );
  }

  // Komponen kartu pilihan sumber gambar.
  static Widget _sourceCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: const Color(0xFFF9EDEF),

      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(
          color: Color(0xFFEBD3D7),
        ),
      ),

      clipBehavior: Clip.antiAlias,

      child: InkWell(
        onTap: onTap,

        child: Padding(
          padding: const EdgeInsets.all(14),

          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,

                decoration: BoxDecoration(
                  color: AppTheme.primary,
                  borderRadius:
                      BorderRadius.circular(14),
                ),

                child: Icon(
                  icon,
                  color: Colors.white,
                  size: 24,
                ),
              ),

              const SizedBox(width: 14),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: AppTheme.primary,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),

                    const SizedBox(height: 4),

                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              const Icon(
                Icons.chevron_right_rounded,
                color: AppTheme.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
