import 'dart:async';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/app_typography.dart';
import '../../core/models/image_config.dart';
import '../../core/models/kantin_model.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/image_service.dart';
import '../../core/services/kantin_profile_service.dart';
import '../../core/theme.dart';
import '../../shared/app_background.dart';
import '../../shared/app_decorated_card.dart';
import '../../shared/app_error_state.dart';
import '../../shared/app_header.dart';
import '../../shared/app_loading.dart';
import '../../shared/app_network_image.dart';
import '../../shared/image_picker_sheet.dart';

class KantinEditPage extends StatefulWidget {
  const KantinEditPage({super.key});
  @override
  State<KantinEditPage> createState() => _KantinEditPageState();
}

class _KantinEditPageState extends State<KantinEditPage> {
  final _owner = AuthService.currentUser?.id;
  final _form = GlobalKey<FormState>();
  final _nama = TextEditingController();
  final _deskripsi = TextEditingController();
  KantinModel? _kantin;
  TimeOfDay? _buka, _tutup;
  ProcessedImage? _image;
  bool _remove = false, _busy = false, _loading = true;
  String? _error;
  StreamSubscription<dynamic>? _auth;
  bool get _sameUser => _owner != null && AuthService.currentUser?.id == _owner;
  bool get _enabled =>
      !_busy && !_loading && _sameUser && _kantin?.isApproved == true;
  String _format(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  TimeOfDay? _parse(String? value) {
    final parts = value?.split(':');
    if (parts == null || parts.length < 2) {
      return null;
    }
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) {
      return null;
    }
    return TimeOfDay(hour: h, minute: m);
  }

  @override
  void initState() {
    super.initState();
    _auth = AuthService.authStateChanges.listen((_) {
      if (mounted && !_sameUser) {
        setState(() {
          _kantin = null;
          _image = null;
          _loading = false;
          _error = 'Sesi pengguna berubah.';
        });
        _nama.clear();
        _deskripsi.clear();
      }
    }, onError: (Object _) {});
    unawaited(_load());
  }

  @override
  void dispose() {
    _auth?.cancel();
    _nama.dispose();
    _deskripsi.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted || !_sameUser) {
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await KantinProfileService.getProfile(_owner!);
      if (!mounted || !_sameUser) {
        return;
      }
      final k = data.kantin;
      if (k == null || !k.isApproved) {
        throw StateError('Kantin tidak dapat diedit.');
      }
      _nama.text = k.nama;
      _deskripsi.text = k.deskripsi;
      setState(() {
        _kantin = k;
        _buka = _parse(k.jamBuka);
        _tutup = _parse(k.jamTutup);
        _image = null;
        _remove = false;
      });
    } catch (_) {
      if (mounted && _sameUser) {
        setState(() {
          _kantin = null;
          _error = 'Kantin tidak dapat diedit atau gagal dimuat.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _pick() async {
    if (!_enabled) {
      return;
    }
    setState(() => _busy = true);
    try {
      final source = await ImagePickerSheet.show(context);
      if (!mounted ||
          !_sameUser ||
          source == null ||
          source == AppPhotoSource.google) {
        return;
      }
      final image = await ImageService.pickAndProcess(
        context: context,
        source: source == AppPhotoSource.camera
            ? ImageSource.camera
            : ImageSource.gallery,
        type: AppImageType.kantin,
      );
      if (mounted && _sameUser && image != null) {
        setState(() {
          _image = image;
          _remove = false;
        });
      }
    } catch (_) {
      if (mounted && _sameUser) {
        _message('Foto gagal diproses. Coba lagi.');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _mirror() async {
    final image = _image;
    if (!_enabled || image == null) {
      return;
    }
    setState(() => _busy = true);
    try {
      final result = await ImageService.mirrorImage(
        image: image,
        type: AppImageType.kantin,
      );
      if (mounted && _sameUser) {
        setState(() => _image = result);
      }
    } catch (_) {
      if (mounted && _sameUser) {
        _message('Foto gagal dibalik.');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _time(bool opening) async {
    if (!_enabled) {
      return;
    }
    final result = await showTimePicker(
      context: context,
      initialTime:
          (opening ? _buka : _tutup) ??
          TimeOfDay(hour: opening ? 7 : 16, minute: 0),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (!mounted || !_enabled || result == null) {
      return;
    }
    setState(() {
      if (opening) {
        _buka = result;
      } else {
        _tutup = result;
      }
    });
  }

  Future<void> _save() async {
    final k = _kantin;
    final buka = _buka;
    final tutup = _tutup;
    if (!_enabled || k == null || _form.currentState?.validate() != true) {
      return;
    }
    if (buka == null ||
        tutup == null ||
        buka.hour * 60 + buka.minute >= tutup.hour * 60 + tutup.minute) {
      _message('Jam tutup harus setelah jam buka pada hari yang sama.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      await KantinProfileService.update(
        owner: _owner!,
        expected: k,
        nama: _nama.text,
        deskripsi: _deskripsi.text,
        jamBuka: _format(buka),
        jamTutup: _format(tutup),
        newImage: _image,
        removeImage: _remove,
      );
      if (!mounted || !_sameUser) {
        return;
      }
      _message('Perubahan kantin berhasil disimpan.');
      Navigator.pop(context, true);
    } catch (_) {
      if (mounted && _sameUser) {
        _message(
          'Penyimpanan belum dapat dipastikan. Periksa koneksi atau buka ulang halaman untuk memuat data terbaru.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = _sameUser ? _kantin : null;
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppHeader(title: const Text('Edit Profil Kantin')),
        body: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: MediaQuery.sizeOf(context).height,
              child: const IgnorePointer(
                child: AppBackground(
                  variant: AppBackgroundVariant.abstractOverlay,
                  overlayOpacity: .12,
                  child: SizedBox.shrink(),
                ),
              ),
            ),
            SafeArea(
              child: _loading && _sameUser
                  ? const AppLoading()
                  : k == null
                  ? Center(
                      child: SingleChildScrollView(
                        child: AppErrorState(
                          message: _error ?? 'Data kantin tidak tersedia.',
                          onRetry: _sameUser ? _load : null,
                        ),
                      ),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 640),
                          child: Form(
                            key: _form,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                AppDecoratedCard(
                                  showBorder: true,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Text(
                                        'Foto Kantin',
                                        style: AppTypography.sectionTitle,
                                      ),
                                      const SizedBox(height: 12),
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(14),
                                        child: AspectRatio(
                                          aspectRatio: 16 / 9,
                                          child: _image != null
                                              ? Image.memory(
                                                  _image!.bytes,
                                                  fit: BoxFit.cover,
                                                )
                                              : AppNetworkImage(
                                                  path: _remove
                                                      ? null
                                                      : k.imageUrl,
                                                  type: AppImageType.kantin,
                                                ),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      const Text(
                                        'Opsional • 16:9 • Maks. 1 MB',
                                      ),
                                      if (_image != null)
                                        Text(
                                          '${_image!.width} × ${_image!.height} px • ${_image!.sizeKb.toStringAsFixed(0)} KB',
                                        ),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 4,
                                        children: [
                                          OutlinedButton.icon(
                                            onPressed: _enabled ? _pick : null,
                                            icon: const Icon(
                                              Icons.photo_camera_outlined,
                                            ),
                                            label: const Text('Pilih Foto'),
                                          ),
                                          if (_image != null)
                                            OutlinedButton.icon(
                                              onPressed: _enabled
                                                  ? _mirror
                                                  : null,
                                              icon: const Icon(Icons.flip),
                                              label: const Text('Mirror'),
                                            ),
                                          if (_image != null ||
                                              (!_remove && k.imageUrl != null))
                                            TextButton.icon(
                                              onPressed: _enabled
                                                  ? () => setState(() {
                                                      _image = null;
                                                      _remove = true;
                                                    })
                                                  : null,
                                              icon: const Icon(
                                                Icons.delete_outline,
                                              ),
                                              label: const Text('Hapus Foto'),
                                            ),
                                          if (_image != null || _remove)
                                            TextButton(
                                              onPressed: _enabled
                                                  ? () => setState(() {
                                                      _image = null;
                                                      _remove = false;
                                                    })
                                                  : null,
                                              child: const Text(
                                                'Pulihkan Foto Lama',
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),
                                AppDecoratedCard(
                                  showBorder: true,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Text(
                                        'Informasi Kantin',
                                        style: AppTypography.sectionTitle,
                                      ),
                                      const SizedBox(height: 16),
                                      TextFormField(
                                        controller: _nama,
                                        enabled: _enabled,
                                        decoration: const InputDecoration(
                                          labelText: 'Nama kantin',
                                          prefixIcon: Icon(
                                            Icons.storefront_outlined,
                                          ),
                                        ),
                                        validator: (v) =>
                                            v == null || v.trim().isEmpty
                                            ? 'Nama wajib diisi.'
                                            : null,
                                      ),
                                      const SizedBox(height: 16),
                                      TextFormField(
                                        controller: _deskripsi,
                                        enabled: _enabled,
                                        maxLines: 4,
                                        decoration: const InputDecoration(
                                          labelText: 'Deskripsi kantin',
                                          alignLabelWithHint: true,
                                        ),
                                        validator: (v) =>
                                            v == null || v.trim().isEmpty
                                            ? 'Deskripsi wajib diisi.'
                                            : null,
                                      ),
                                      const SizedBox(height: 16),
                                      const Text('Lokasi kantin'),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          const Icon(
                                            Icons.lock_outline,
                                            color: AppTheme.primary,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(child: Text(k.lokasi)),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      const Text('Lokasi dikelola oleh admin.'),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),
                                AppDecoratedCard(
                                  showBorder: true,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Text(
                                        'Jam Operasional',
                                        style: AppTypography.sectionTitle,
                                      ),
                                      const Text('Waktu Indonesia Barat (WIB)'),
                                      const SizedBox(height: 12),
                                      OutlinedButton.icon(
                                        onPressed: _enabled
                                            ? () => _time(true)
                                            : null,
                                        icon: const Icon(Icons.schedule),
                                        label: Text(
                                          'Jam buka: ${_buka == null ? "Pilih jam" : _format(_buka!)}',
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      OutlinedButton.icon(
                                        onPressed: _enabled
                                            ? () => _time(false)
                                            : null,
                                        icon: const Icon(Icons.schedule),
                                        label: Text(
                                          'Jam tutup: ${_tutup == null ? "Pilih jam" : _format(_tutup!)}',
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 24),
                                if (_busy) const LinearProgressIndicator(),
                                FilledButton.icon(
                                  onPressed: _enabled ? _save : null,
                                  icon: const Icon(Icons.save_outlined),
                                  label: Text(
                                    _busy ? 'Memproses...' : 'Simpan Perubahan',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
