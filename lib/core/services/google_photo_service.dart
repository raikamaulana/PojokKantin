import 'dart:async';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart' show debugPrint;
import '../models/image_config.dart';
import 'auth_service.dart';
import 'image_service.dart';

class GooglePhotoService {
  GooglePhotoService._();

  static const int _maxDownloadBytes =
      5 * 1024 * 1024;

  static const Duration _timeout =
      Duration(seconds: 20);

  static bool get isAvailable =>
      AuthService.googlePhotoUrl != null;

  // Mengambil dan memproses foto profil Google.
  static Future<ProcessedImage> fetchProfilePhoto() async {
    final userId = AuthService.currentUser?.id;
    final photoUrl = AuthService.googlePhotoUrl;

    if (userId == null || photoUrl == null) {
      throw StateError(
        'Foto profil Google tidak tersedia.',
      );
    }

    final uri = Uri.parse(photoUrl);
    final client = http.Client();

    try {
      final bytes = await _downloadImage(
        client,
        uri,
      ).timeout(_timeout);

      if (AuthService.currentUser?.id != userId) {
        throw StateError(
          'Session pengguna telah berubah.',
        );
      }

      final result = await ImageService.processBytes(
        bytes: bytes,
        type: AppImageType.profile,
      );

      if (AuthService.currentUser?.id != userId) {
        throw StateError(
          'Session pengguna telah berubah.',
        );
      }

      return result;
    } finally {
      client.close();
    }
  }

  static Future<Uint8List> _downloadImage(
    http.Client client,
    Uri uri,
  ) async {
    final request = http.Request('GET', uri)
      ..followRedirects = false;

    debugPrint('[GooglePhoto] Memulai download...');

    final response = await client.send(request);

    debugPrint(
      '[GooglePhoto] Status: ${response.statusCode}',
    );

    debugPrint(
      '[GooglePhoto] Content-Type: '
      '${response.headers['content-type']}',
    );

    if (response.statusCode != 200) {
      throw StateError(
        'Google tidak dapat menyediakan foto profil.',
      );
    }

    final contentType =
        response.headers['content-type'] ?? '';

    if (!contentType.toLowerCase().startsWith('image/')) {
      throw const FormatException(
        'Respons bukan merupakan gambar.',
      );
    }

    final contentLength = response.contentLength;

    if (contentLength != null &&
        contentLength > _maxDownloadBytes) {
      throw StateError(
        'Ukuran foto Google terlalu besar.',
      );
    }

    final builder = BytesBuilder(copy: false);

    await for (final chunk in response.stream) {
      if (builder.length + chunk.length >
          _maxDownloadBytes) {
        throw StateError(
          'Ukuran foto Google terlalu besar.',
        );
      }

      builder.add(chunk);
    }

    final bytes = builder.takeBytes();

    if (bytes.isEmpty) {
      throw const FormatException(
        'Foto Google kosong.',
      );
    }

    return bytes;
  }
}
