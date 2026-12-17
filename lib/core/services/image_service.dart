import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';

import '../models/image_config.dart';
import '../theme.dart';

class ProcessedImage {
  final Uint8List bytes;
  final int width;
  final int height;
  final int originalBytes;

  const ProcessedImage({
    required this.bytes,
    required this.width,
    required this.height,
    required this.originalBytes,
  });

  int get sizeBytes => bytes.lengthInBytes;

  double get sizeKb => sizeBytes / 1000;

  double get originalSizeKb => originalBytes / 1000;
}

class ImageService {
  ImageService._();

  static final ImagePicker _picker = ImagePicker();

  // Memilih gambar, crop, dan kompresi.
  static Future<ProcessedImage?> pickAndProcess({
    required BuildContext context,
    required ImageSource source,
    required AppImageType type,
  }) async {
    final config = ImageConfig.forType(type);

    debugPrint('[ImageService] Membuka image picker...');

    final pickedFile = await _picker.pickImage(
      source: source,
      maxWidth: kIsWeb ? null : 2400,
      maxHeight: kIsWeb ? null : 2400,
    );

    if (pickedFile == null) return null;

    debugPrint('[ImageService] Foto berhasil dipilih.');

    final originalBytes = await pickedFile.length();

    debugPrint('[ImageService] Ukuran awal: $originalBytes bytes.');

    if (!context.mounted) return null;

    debugPrint('[ImageService] Membuka cropper...');

    final croppedFile = await ImageCropper().cropImage(
      sourcePath: pickedFile.path,

      maxWidth: config.width,
      maxHeight: config.height,

      aspectRatio: CropAspectRatio(
        ratioX: config.width.toDouble(),
        ratioY: config.height.toDouble(),
      ),

      compressFormat: ImageCompressFormat.jpg,
      compressQuality: 95,

      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: 'Sesuaikan Foto',
          toolbarColor: AppTheme.primary,
          toolbarWidgetColor: Colors.white,
          activeControlsWidgetColor: AppTheme.primary,
          lockAspectRatio: true,
        ),

        if (kIsWeb)
          WebUiSettings(
            context: context,
            presentStyle: WebPresentStyle.page,
            size: const CropperSize(
              width: 400,
              height: 400,
            ),
          ),
      ],
    );

    // Pengguna membatalkan crop.
    if (croppedFile == null) return null;

    debugPrint('[ImageService] Crop berhasil.');

    final croppedBytes = await croppedFile.readAsBytes();

    debugPrint('[ImageService] Membaca hasil crop berhasil.');
    debugPrint('[ImageService] Memulai kompresi...');

    // Pemrosesan di isolate pada Android.
    // Pada Web, compute berjalan di event loop.
    final result = await compute(
      _processImage,
      <String, dynamic>{
        'bytes': croppedBytes,
        'width': config.width,
        'height': config.height,
        'targetBytes': config.targetBytes,
        'maxBytes': config.maxBytes,
        'originalBytes': originalBytes,
      },
    );

    debugPrint('[ImageService] Kompresi berhasil.');
    debugPrint('[ImageService] Ukuran akhir: ${result.sizeKb} KB.');

    return result;
  }

  // Memproses gambar dari data bytes.
  // Digunakan untuk foto Google dan sumber gambar lainnya.
  static Future<ProcessedImage> processBytes({
    required Uint8List bytes,
    required AppImageType type,
  }) async {
    if (bytes.isEmpty) {
      throw const FormatException(
        'Data gambar kosong.',
      );
    }

    final config = ImageConfig.forType(type);

    return compute(
      _processImage,
      <String, dynamic>{
        'bytes': bytes,
        'width': config.width,
        'height': config.height,
        'targetBytes': config.targetBytes,
        'maxBytes': config.maxBytes,
        'originalBytes': bytes.lengthInBytes,
      },
    );
  }

  // Membalik gambar secara horizontal.
  static Future<ProcessedImage> mirrorImage({
    required ProcessedImage image,
    required AppImageType type,
  }) async {
    final config = ImageConfig.forType(type);

    return compute(
      _mirrorProcessedImage,
      <String, dynamic>{
        'bytes': image.bytes,
        'width': config.width,
        'height': config.height,
        'targetBytes': config.targetBytes,
        'maxBytes': config.maxBytes,
        'originalBytes': image.originalBytes,
      },
    );
  }
}

// Fungsi terpisah untuk proses kompresi.
ProcessedImage _processImage(
  Map<String, dynamic> data,
) {
  final bytes = data['bytes'] as Uint8List;

  final width = data['width'] as int;
  final height = data['height'] as int;

  final targetBytes = data['targetBytes'] as int;
  final maxBytes = data['maxBytes'] as int;

  final originalBytes = data['originalBytes'] as int;

  final decoded = img.decodeImage(bytes);

  if (decoded == null) {
    throw FormatException(
      'Format gambar tidak dapat diproses.',
    );
  }

  final oriented = img.bakeOrientation(decoded);

  // Memastikan rasio dan resolusi hasil sesuai.
  final resized = img.copyResizeCropSquare;

  final img.Image output;

  if (width == height) {
    output = resized(
      oriented,
      size: width,
      interpolation: img.Interpolation.linear,
    );
  } else {
    final targetRatio = width / height;
    final sourceRatio =
        oriented.width / oriented.height;

    img.Image cropped = oriented;

    if (sourceRatio > targetRatio) {
      final cropWidth =
          (oriented.height * targetRatio).round();

      cropped = img.copyCrop(
        oriented,
        x: (oriented.width - cropWidth) ~/ 2,
        y: 0,
        width: cropWidth,
        height: oriented.height,
      );
    } else if (sourceRatio < targetRatio) {
      final cropHeight =
          (oriented.width / targetRatio).round();

      cropped = img.copyCrop(
        oriented,
        x: 0,
        y: (oriented.height - cropHeight) ~/ 2,
        width: oriented.width,
        height: cropHeight,
      );
    }

    output = img.copyResize(
      cropped,
      width: width,
      height: height,
      interpolation: img.Interpolation.linear,
    );
  }

  // Buat gambar baru agar metadata EXIF
  // seperti informasi lokasi tidak ikut terbawa.
  final cleanImage = img.Image(
    width: output.width,
    height: output.height,
    numChannels: 3,
  );

  img.compositeImage(cleanImage, output);

  // Turunkan kualitas JPEG secara bertahap.
  Uint8List result = img.encodeJpg(
    cleanImage,
    quality: 90,
  );

  for (
    int quality = 85;
    result.lengthInBytes > targetBytes &&
        quality >= 30;
    quality -= 5
  ) {
    result = img.encodeJpg(
      cleanImage,
      quality: quality,
    );
  }

  // Jangan mengembalikan gambar yang melebihi
  // batas maksimum bucket.
  if (result.lengthInBytes > maxBytes) {
    throw StateError(
      'Ukuran foto masih terlalu besar.',
    );
  }

  return ProcessedImage(
    bytes: result,
    width: cleanImage.width,
    height: cleanImage.height,
    originalBytes: originalBytes,
  );
}

// Memproses mirroring di isolate.
ProcessedImage _mirrorProcessedImage(
  Map<String, dynamic> data,
) {
  final bytes = data['bytes'] as Uint8List;

  final decoded = img.decodeImage(bytes);

  if (decoded == null) {
    throw const FormatException(
      'Foto tidak dapat diproses.',
    );
  }

  final mirrored = img.flipHorizontal(decoded);

  return _processImage(
    <String, dynamic>{
      ...data,
      'bytes': img.encodePng(mirrored),
    },
  );
}