import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/app_gradients.dart';
import '../../core/app_typography.dart';
import '../../core/models/image_config.dart';
import '../../core/models/kantin_location.dart';
import '../../core/models/kantin_registration_status.dart';
import '../../core/route_names.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/image_service.dart';
import '../../core/services/kantin_application_service.dart';
import '../../core/services/kantin_service.dart';
import '../../core/theme.dart';
import '../../shared/app_background.dart';
import '../../shared/app_decorated_card.dart';
import '../../shared/app_error_state.dart';
import '../../shared/app_header.dart';
import '../../shared/app_loading.dart';
import '../../shared/app_network_image.dart';
import '../../shared/app_section_header.dart';
import '../../shared/image_picker_sheet.dart';

class KantinDaftarPage extends StatefulWidget {
  const KantinDaftarPage({super.key});
  @override
  State<KantinDaftarPage> createState() => _KantinDaftarPageState();
}

class _KantinDaftarPageState extends State<KantinDaftarPage> {
  final _form = GlobalKey<FormState>();
  final _nama = TextEditingController();
  final _deskripsi = TextEditingController();
  final _owner = AuthService.currentUser?.id;
  List<KantinSlot> _slots = [];
  String? _slotId, _oldPhoto, _reason, _error;
  ProcessedImage? _image, _original;
  TimeOfDay _buka = const TimeOfDay(hour: 7, minute: 0);
  TimeOfDay _tutup = const TimeOfDay(hour: 16, minute: 0);
  bool _loading = true,
      _saving = false,
      _processing = false,
      _mirrored = false,
      _initialized = false;
  bool get _busy => _loading || _saving || _processing;
  bool get _sameUser => _owner != null && AuthService.currentUser?.id == _owner;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nama.dispose();
    _deskripsi.dispose();
    super.dispose();
  }

  TimeOfDay _parse(String? s, TimeOfDay fallback) {
    final parts = s?.split(':');
    if (parts == null || parts.length < 2) return fallback;
    final h = int.tryParse(parts[0]), m = int.tryParse(parts[1]);
    return h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59
        ? fallback
        : TimeOfDay(hour: h, minute: m);
  }

  String _time(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  int _minutes(TimeOfDay t) => t.hour * 60 + t.minute;
  void _message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await KantinService.getMyKantins();
      if (!mounted || !_sameUser) return;
      final current = KantinApplicationService.currentApplication(rows);
      if (current != null && current.status.occupiesSlot) {
        Navigator.pushReplacementNamed(context, AppRoutes.kantinMenunggu);
        return;
      }
      final slots = await KantinService.getSlots();
      if (!mounted || !_sameUser) return;
      setState(() {
        _slots = slots.where((s) => s.isActive).toList();
        if (!_initialized &&
            current?.status == KantinRegistrationStatus.rejected) {
          final rejected = current!;
          _nama.text = rejected.nama;
          _deskripsi.text = rejected.deskripsi;
          _oldPhoto = rejected.imageUrl;
          _reason = rejected.alasanPenolakan;
          _buka = _parse(rejected.jamBuka, _buka);
          _tutup = _parse(rejected.jamTutup, _tutup);
          _slotId = rejected.slotId;
        }
        if (!_slots.any((s) => s.id == _slotId && s.isAvailable)) {
          _slotId = null;
        }
        _initialized = true;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Gagal memuat pengajuan atau lokasi. Coba lagi.',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pick() async {
    FocusScope.of(context).unfocus();
    setState(() => _processing = true);
    try {
      final source = await ImagePickerSheet.show(context);
      if (!mounted ||
          !_sameUser ||
          source == null ||
          source == AppPhotoSource.google) {
        return;
      }
      final photo = await ImageService.pickAndProcess(
        context: context,
        source: source == AppPhotoSource.camera
            ? ImageSource.camera
            : ImageSource.gallery,
        type: AppImageType.kantin,
      );
      if (mounted && _sameUser && photo != null) {
        setState(() {
          _image = photo;
          _original = photo;
          _mirrored = false;
        });
      }
    } catch (_) {
      _message('Foto gagal diproses. Coba foto lain.');
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  Future<void> _mirror() async {
    final original = _original;
    if (original == null) return;
    setState(() => _processing = true);
    try {
      final result = _mirrored
          ? original
          : await ImageService.mirrorImage(
              image: original,
              type: AppImageType.kantin,
            );
      if (mounted && _sameUser) {
        setState(() {
          _image = result;
          _mirrored = !_mirrored;
        });
      }
    } catch (_) {
      _message('Foto gagal dibalik.');
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  Future<void> _pickTime(bool opening) async {
    FocusScope.of(context).unfocus();
    final result = await showTimePicker(
      context: context,
      initialTime: opening ? _buka : _tutup,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (mounted && result != null) {
      setState(() {
        if (opening) {
          _buka = result;
        } else {
          _tutup = result;
        }
      });
    }
  }

  Future<void> _submit() async {
    if (_busy || !_sameUser || !(_form.currentState?.validate() ?? false)) {
      return;
    }
    if (_slotId == null) {
      _message('Pilih slot yang tersedia.');
      return;
    }
    if (_minutes(_buka) >= _minutes(_tutup)) {
      _message('Jam tutup harus setelah jam buka pada hari yang sama.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      await KantinApplicationService.submit(
        ownerId: _owner!,
        nama: _nama.text,
        deskripsi: _deskripsi.text,
        slotId: _slotId!,
        jamBuka: _time(_buka),
        jamTutup: _time(_tutup),
        image: _image,
        existingImagePath: _oldPhoto,
      );
      if (mounted && _sameUser) {
        Navigator.pushReplacementNamed(context, AppRoutes.kantinMenunggu);
      }
    } catch (_) {
      if (!mounted || !_sameUser) return;
      _message(
        'Pengajuan belum dapat dikonfirmasi. Memeriksa status dan ketersediaan lokasi kembali.',
      );
      await _load();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving && !_processing,
    child: Scaffold(
      appBar: AppHeader(title: const Text('Daftar Jadi Penjual')),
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
            child: !_sameUser
                ? const Center(child: Text('Sesi pengguna berubah.'))
                : _loading
                ? const AppLoading(message: 'Memuat lokasi kantin...')
                : _error != null
                ? SingleChildScrollView(
                    child: AppErrorState(message: _error!, onRetry: _load),
                  )
                : _content(),
          ),
        ],
      ),
    ),
  );

  Widget _content() => SingleChildScrollView(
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
                variant: AppCardVariant.maroon,
                showAbstract: true,
                overlayOpacity: .3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Mulai langkah barumu!',
                      style: AppTypography.handwritten.copyWith(
                        color: Colors.white70,
                      ),
                    ),
                    Text(
                      'Buka kantinmu di Pojok Kantin.',
                      style: AppTypography.hero.copyWith(color: Colors.white),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Pengajuan akan diperiksa oleh admin.',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
              if (_reason != null) ...[
                const SizedBox(height: 16),
                AppDecoratedCard(
                  variant: AppCardVariant.blush,
                  child: Text('Alasan penolakan sebelumnya: $_reason'),
                ),
              ],
              const SizedBox(height: 20),
              AppDecoratedCard(
                showBorder: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const AppSectionHeader(title: 'Informasi Kantin'),
                    const SizedBox(height: 16),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: _image != null
                            ? Image.memory(_image!.bytes, fit: BoxFit.cover)
                            : AppNetworkImage(
                                path: _oldPhoto,
                                type: AppImageType.kantin,
                              ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Foto kantin (opsional) • 16:9',
                      style: AppTypography.caption,
                    ),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _pick,
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: Text(
                        _image != null || _oldPhoto != null
                            ? 'Ganti Foto'
                            : 'Tambah Foto',
                      ),
                    ),
                    if (_image != null) ...[
                      Text(
                        '${_image!.width} × ${_image!.height} px • ${_image!.sizeKb.toStringAsFixed(1)} KB',
                        style: AppTypography.caption,
                      ),
                      OutlinedButton(
                        onPressed: _busy ? null : _mirror,
                        child: Text(
                          _mirrored ? 'Kembalikan Foto' : 'Mirror Foto',
                        ),
                      ),
                    ],
                    if (_image != null || _oldPhoto != null)
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => setState(() {
                                _image = null;
                                _original = null;
                                _oldPhoto = null;
                                _mirrored = false;
                              }),
                        child: const Text('Hapus Foto'),
                      ),
                    if (_processing) const LinearProgressIndicator(),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _nama,
                      enabled: !_busy,
                      decoration: const InputDecoration(
                        labelText: 'Nama Kantin',
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Nama kantin wajib diisi.'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _deskripsi,
                      enabled: !_busy,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Deskripsi Kantin',
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Deskripsi wajib diisi.'
                          : null,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              AppDecoratedCard(
                showBorder: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppSectionHeader(
                      title: 'Lokasi Kantin',
                      subtitle: 'Pilih slot yang tersedia.',
                      actionLabel: 'Refresh',
                      onAction: _busy ? null : _load,
                    ),
                    const SizedBox(height: 12),
                    if (!_slots.any((s) => s.isAvailable))
                      const Text('Belum ada slot tersedia.'),
                    for (final zone in _slots.map((s) => s.zoneId).toSet()) ...[
                      Text(
                        _slots.firstWhere((s) => s.zoneId == zone).namaZona,
                        style: AppTypography.cardTitle,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final slot
                              in (_slots.where((s) => s.zoneId == zone).toList()
                                ..sort((a, b) => a.nomor.compareTo(b.nomor))))
                            _slot(slot),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),
              AppDecoratedCard(
                variant: AppCardVariant.cream,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const AppSectionHeader(
                      title: 'Jam Operasional',
                      subtitle: 'Waktu Indonesia Barat (WIB)',
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : () => _pickTime(true),
                      icon: const Icon(Icons.schedule),
                      label: Text('Jam buka: ${_time(_buka)}'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : () => _pickTime(false),
                      icon: const Icon(Icons.schedule),
                      label: Text('Jam tutup: ${_time(_tutup)}'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _busy || _slotId == null ? null : _submit,
                icon: const Icon(Icons.send_outlined),
                label: Text(
                  _saving ? 'Mengirim pengajuan...' : 'Kirim Pengajuan',
                ),
              ),
              if (_saving) const LinearProgressIndicator(),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _slot(KantinSlot slot) => ChoiceChip(
    label: Text(
      'No. ${slot.nomor}\n${slot.status.label}',
      textAlign: TextAlign.center,
    ),
    selected: _slotId == slot.id,
    onSelected: _busy || !slot.isAvailable
        ? null
        : (value) => setState(() => _slotId = value ? slot.id : null),
    selectedColor: AppTheme.tint,
  );
}
