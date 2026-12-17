import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_gradients.dart';
import '../../core/app_typography.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/models/kantin_location.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/kantin_location_service.dart';
import '../../core/services/kantin_service.dart';
import '../../core/theme.dart';
import '../../shared/app_background.dart';
import '../../shared/app_decorated_card.dart';
import '../../shared/app_drawer.dart';
import '../../shared/app_empty_state.dart';
import '../../shared/app_error_state.dart';
import '../../shared/app_header.dart';
import '../../shared/app_loading.dart';
import '../../shared/app_section_header.dart';

class AdminLokasiPage extends StatefulWidget {
  const AdminLokasiPage({super.key});

  @override
  State<AdminLokasiPage> createState() => _AdminLokasiPageState();
}

class _AdminLokasiPageState extends State<AdminLokasiPage> {
  List<KantinZone> _zones = [];
  List<KantinSlot> _slots = [];
  bool _loading = true;
  bool _saving = false;
  bool _loaded = false;
  String? _error;
  String? _loadedUser;
  int _requestId = 0;

  bool get _busy => _loading || _saving;
  bool get _canEdit =>
      !_busy &&
      _loaded &&
      _loadedUser != null &&
      AuthService.currentUser?.id == _loadedUser;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final requestId = ++_requestId;
    final userId = AuthService.currentUser?.id;
    setState(() {
      _loading = true;
      _error = null;
      if (_loadedUser != userId) {
        _loaded = false;
        _zones = [];
        _slots = [];
      }
    });
    try {
      final profile = await AuthService.getCurrentProfile();
      if (!mounted || requestId != _requestId) return;
      if (userId == null ||
          profile['id'] != userId ||
          profile['role'] != 'admin' ||
          AuthService.currentUser?.id != userId) {
        throw StateError('Akses admin tidak tersedia.');
      }
      final zones = await KantinService.getZones();
      final slots = await KantinService.getSlots();
      if (!mounted || requestId != _requestId) return;
      if (AuthService.currentUser?.id != userId) {
        throw StateError('Session berubah.');
      }
      setState(() {
        _zones = zones;
        _slots = slots;
        _loaded = true;
        _loadedUser = userId;
      });
    } catch (error) {
      if (!mounted || requestId != _requestId) return;
      debugPrint('[AdminLokasi] load: ${error.runtimeType}');
      setState(() {
        _loaded = false;
        _zones = [];
        _slots = [];
        _error = 'Gagal memuat lokasi. Periksa koneksi dan hak akses akun.';
      });
    } finally {
      if (mounted && requestId == _requestId) setState(() => _loading = false);
    }
  }

  List<KantinSlot> _slotsFor(KantinZone zone) =>
      _slots.where((s) => s.zoneId == zone.id).toList()
        ..sort((a, b) => a.nomor.compareTo(b.nomor));

  bool _occupied(KantinSlot slot) =>
      slot.status == KantinSlotStatus.terisi ||
      slot.status == KantinSlotStatus.pengajuan ||
      slot.status == KantinSlotStatus.suspended;

  void _message(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  String _errorMessage(Object error) {
    if (error is PostgrestException) {
      switch (error.code) {
        case '23505':
          return 'Data sudah digunakan. Gunakan nomor slot lain atau periksa nama zona.';
        case '23503':
          return 'Lokasi masih terkait dengan data lain.';
        case '23514':
          return 'Perubahan tidak memenuhi aturan lokasi. Periksa status dan nomor slot.';
        case '42501':
          return 'Akun tidak memiliki izin mengubah lokasi.';
        case 'PGRST116':
          return 'Data telah berubah atau tidak tersedia. Periksa daftar terbaru.';
        case 'P0001':
          return error.message;
      }
    }
    return 'Perubahan belum dapat dipastikan. Periksa daftar terbaru sebelum mencoba lagi.';
  }

  Future<void> _save(Future<void> Function() action, String success) async {
    if (!_canEdit) return;
    final userId = _loadedUser;
    setState(() => _saving = true);
    try {
      await action();
      if (!mounted || AuthService.currentUser?.id != userId) return;
      _message(success);
    } catch (error) {
      if (!mounted || AuthService.currentUser?.id != userId) return;
      debugPrint('[AdminLokasi] save: ${error.runtimeType}');
      _message(_errorMessage(error));
    } finally {
      if (mounted) {
        // Muat ulang juga jika respons mutasi gagal: server mungkin sudah
        // menyimpan perubahan sebelum koneksi terputus.
        await _load();
        if (mounted) setState(() => _saving = false);
      }
    }
  }

  Future<void> _editZone([KantinZone? zone]) async {
    if (!_canEdit) return;
    final result = await showDialog<_ZoneInput>(
      context: context,
      builder: (_) => _ZoneDialog(zone: zone),
    );
    if (!mounted || result == null || !_canEdit) return;
    await _save(
      () => zone == null
          ? KantinLocationService.createZone(
              nama: result.nama,
              deskripsi: result.deskripsi,
            )
          : KantinLocationService.updateZone(
              id: zone.id,
              nama: result.nama,
              deskripsi: result.deskripsi,
            ),
      zone == null ? 'Zona berhasil ditambahkan.' : 'Zona berhasil diperbarui.',
    );
  }

  Future<void> _editSlot(KantinZone zone, [KantinSlot? slot]) async {
    if (!_canEdit || (slot != null && _occupied(slot))) return;
    final existing = _slotsFor(zone);
    // Pilih nomor kosong pertama, bukan panjang list + 1.
    final taken = existing.map((s) => s.nomor).toSet();
    var suggested = 1;
    while (taken.contains(suggested)) {
      suggested++;
    }
    final result = await showDialog<int>(
      context: context,
      builder: (_) => _SlotDialog(
        zone: zone,
        slot: slot,
        suggested: suggested,
        taken: existing
            .where((s) => s.id != slot?.id)
            .map((s) => s.nomor)
            .toSet(),
      ),
    );
    if (!mounted || result == null || !_canEdit) return;
    await _save(
      () => slot == null
          ? KantinLocationService.createSlot(zoneId: zone.id, nomor: result)
          : KantinLocationService.updateSlotNumber(id: slot.id, nomor: result),
      slot == null
          ? 'Slot berhasil ditambahkan.'
          : 'Nomor slot berhasil diperbarui.',
    );
  }

  Future<bool> _confirm(String title, String message, String action) async {
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(title),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(action),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<bool> _confirmDelete(String title, String message) async {
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            icon: const Icon(Icons.delete_outline, color: AppTheme.error),
            title: Text(title),
            content: Text(message),
            scrollable: true,
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Batal'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.error,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Hapus Permanen'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _deleteZone(KantinZone zone) async {
    if (!_canEdit || _slotsFor(zone).any(_occupied)) return;
    final count = _slotsFor(zone).length;
    final ok = await _confirmDelete(
      'Hapus zona?',
      '${zone.nama} dan seluruh slotnya (saat ini $count) akan dihapus permanen. '
          'Database akan menolak jika masih ada referensi kantin atau pengajuan. '
          'Tindakan ini tidak dapat dibatalkan.',
    );
    if (!mounted || !ok || !_canEdit) return;
    await _save(
      () => KantinLocationService.deleteZone(id: zone.id),
      'Zona berhasil dihapus.',
    );
  }

  Future<void> _deleteSlot(KantinSlot slot) async {
    if (!_canEdit || _occupied(slot)) return;
    final ok = await _confirmDelete(
      'Hapus slot?',
      '${slot.lokasi} akan dihapus permanen. Database akan menolak jika masih ada '
          'referensi kantin atau pengajuan. Tindakan ini tidak dapat dibatalkan.',
    );
    if (!mounted || !ok || !_canEdit) return;
    await _save(
      () => KantinLocationService.deleteSlot(id: slot.id),
      'Slot berhasil dihapus.',
    );
  }

  Future<void> _toggleZone(KantinZone zone) async {
    if (!_canEdit) return;
    if (zone.isActive && _slotsFor(zone).any(_occupied)) {
      _message('Zona masih memiliki slot terisi atau dicadangkan.');
      return;
    }
    final active = !zone.isActive;
    final ok = await _confirm(
      active ? 'Aktifkan zona?' : 'Nonaktifkan zona?',
      active
          ? '${zone.nama} akan aktif kembali. Slot yang dinonaktifkan sendiri tetap nonaktif.'
          : '${zone.nama} beserta seluruh slotnya tidak tersedia untuk pengajuan. Riwayat tetap tersimpan.',
      active ? 'Aktifkan' : 'Nonaktifkan',
    );
    if (!mounted || !ok || !_canEdit) return;
    await _save(
      () => KantinLocationService.setZoneActive(id: zone.id, active: active),
      'Status zona berhasil diperbarui.',
    );
  }

  Future<void> _toggleSlot(KantinSlot slot) async {
    if (!_canEdit) return;
    if (slot.slotActive && _occupied(slot)) {
      _message('Slot masih ditempati atau dicadangkan.');
      return;
    }
    final active = !slot.slotActive;
    final ok = await _confirm(
      active ? 'Aktifkan slot?' : 'Nonaktifkan slot?',
      active
          ? '${slot.lokasi} akan aktif secara individual. Ketersediaan tetap mengikuti status zona.'
          : '${slot.lokasi} tidak dapat dipilih untuk pengajuan. Riwayat tetap tersimpan.',
      active ? 'Aktifkan' : 'Nonaktifkan',
    );
    if (!mounted || !ok || !_canEdit) return;
    await _save(
      () => KantinLocationService.setSlotActive(id: slot.id, active: active),
      'Status slot berhasil diperbarui.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final available = _loaded && _loadedUser == AuthService.currentUser?.id;
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppHeader(
          title: const Text('Kelola Lokasi Kantin'),
          actions: [
            IconButton(
              tooltip: 'Muat ulang',
              onPressed: _busy ? null : _load,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        drawer: const AppDrawer(),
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
                  overlayOpacity: 0.10,
                  child: SizedBox.shrink(),
                ),
              ),
            ),
            SafeArea(
              child: !available
                  ? (_loading
                        ? const AppLoading(message: 'Memuat lokasi kantin...')
                        : Center(
                            child: SingleChildScrollView(
                              child: AppErrorState(
                                message: _error ?? 'Data belum tersedia.',
                                onRetry: _busy ? null : _load,
                              ),
                            ),
                          ))
                  : RefreshIndicator(
                      onRefresh: () async {
                        if (!_busy) await _load();
                      },
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(AppSpacing.pagePadding),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 960),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'Atur ruang, dukung usaha.',
                                  style: AppTypography.handwritten.copyWith(
                                    color: AppTheme.primary,
                                  ),
                                ),
                                const AppSectionHeader(
                                  title: 'Lokasi Kantin Kampus',
                                  subtitle:
                                      'Kelola zona dan kapasitas tempat berjualan.',
                                ),
                                const SizedBox(height: 16),
                                if (_busy) ...[
                                  const LinearProgressIndicator(),
                                  const SizedBox(height: 12),
                                ],
                                _statistics(),
                                const SizedBox(height: AppSpacing.sectionGap),
                                const AppSectionHeader(
                                  title: 'Daftar Zona',
                                  subtitle:
                                      'Ketuk slot untuk melihat detail dan pengaturan.',
                                ),
                                const SizedBox(height: 12),
                                FilledButton.icon(
                                  onPressed: _canEdit
                                      ? () => _editZone()
                                      : null,
                                  icon: const Icon(Icons.add_rounded),
                                  label: const Text('Tambah Zona'),
                                ),
                                const SizedBox(height: 16),
                                if (_zones.isEmpty)
                                  const AppEmptyState(
                                    icon: Icons.map_outlined,
                                    title: 'Belum Ada Zona',
                                    description:
                                        'Tambahkan zona untuk menyediakan lokasi kantin.',
                                  ),
                                for (final zone in _zones) ...[
                                  _zoneCard(zone),
                                  const SizedBox(height: 14),
                                ],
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

  Widget _statistics() => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth >= 760
          ? 4
          : constraints.maxWidth >= 280
          ? 2
          : 1;
      final width = (constraints.maxWidth - 12 * (columns - 1)) / columns;
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          SizedBox(
            width: width,
            child: _stat(
              'Zona Aktif',
              _zones.where((z) => z.isActive).length,
              Icons.map_outlined,
              AppCardVariant.sage,
              const Color(0xFF315E3B),
            ),
          ),
          SizedBox(
            width: width,
            child: _stat(
              'Total Slot',
              _slots.length,
              Icons.location_on_outlined,
              AppCardVariant.blush,
              AppTheme.primary,
            ),
          ),
          SizedBox(
            width: width,
            child: _stat(
              'Slot Tersedia',
              _slots.where((s) => s.isAvailable).length,
              Icons.check_circle_outline,
              AppCardVariant.lavender,
              const Color(0xFF634780),
            ),
          ),
          SizedBox(
            width: width,
            child: _stat(
              'Terisi / Cadangan',
              _slots.where(_occupied).length,
              Icons.storefront_outlined,
              AppCardVariant.peach,
              const Color(0xFF835022),
            ),
          ),
        ],
      );
    },
  );

  Widget _stat(
    String title,
    int count,
    IconData icon,
    AppCardVariant variant,
    Color color,
  ) => AppDecoratedCard(
    variant: variant,
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color),
        const SizedBox(height: 8),
        Text('$count', style: AppTypography.statistic.copyWith(color: color)),
        Text(title, style: AppTypography.caption.copyWith(color: color)),
      ],
    ),
  );

  Widget _zoneCard(KantinZone zone) {
    final slots = _slotsFor(zone);
    final occupied = slots.any(_occupied);
    return AppDecoratedCard(
      showBorder: true,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppTheme.tint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.map_outlined, color: AppTheme.primary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(zone.nama, style: AppTypography.cardTitle),
                    Text(
                      '${slots.length} slot • ${slots.where((s) => s.isAvailable).length} tersedia',
                      style: AppTypography.caption.copyWith(
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      zone.isActive ? 'Aktif' : 'Nonaktif',
                      style: AppTypography.caption.copyWith(
                        color: zone.isActive
                            ? AppTheme.success
                            : AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Edit zona',
                onPressed: _canEdit ? () => _editZone(zone) : null,
                icon: const Icon(Icons.edit_outlined),
              ),
            ],
          ),
          if (zone.deskripsi?.trim().isNotEmpty == true) ...[
            const SizedBox(height: 8),
            Text(zone.deskripsi!, style: AppTypography.description),
          ],
          const SizedBox(height: 14),
          if (slots.isEmpty)
            const Text(
              'Belum ada slot pada zona ini.',
              style: AppTypography.description,
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 600
                    ? 4
                    : constraints.maxWidth >= 270
                    ? 3
                    : constraints.maxWidth >= 170
                    ? 2
                    : 1;
                final width =
                    (constraints.maxWidth - 8 * (columns - 1)) / columns;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final slot in slots)
                      SizedBox(width: width, child: _slotTile(zone, slot)),
                  ],
                );
              },
            ),
          if (!zone.isActive) ...[
            const SizedBox(height: 10),
            const Text(
              'Zona nonaktif: seluruh slot tidak tersedia.',
              style: AppTypography.caption,
            ),
          ] else if (occupied) ...[
            const SizedBox(height: 10),
            const Text(
              'Zona belum dapat dinonaktifkan karena ada slot terisi atau dicadangkan.',
              style: AppTypography.caption,
            ),
          ],
          const Divider(height: 24),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              TextButton.icon(
                onPressed: _canEdit ? () => _editSlot(zone) : null,
                icon: const Icon(Icons.add_circle_outline),
                label: const Text('Tambah Slot'),
              ),
              TextButton.icon(
                onPressed: _canEdit && (!zone.isActive || !occupied)
                    ? () => _toggleZone(zone)
                    : null,
                icon: Icon(
                  zone.isActive
                      ? Icons.pause_circle_outline
                      : Icons.play_circle_outline,
                ),
                label: Text(
                  zone.isActive ? 'Nonaktifkan Zona' : 'Aktifkan Zona',
                ),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: AppTheme.error),
                onPressed: _canEdit && !occupied
                    ? () => _deleteZone(zone)
                    : null,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Hapus Zona'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Color _slotColor(KantinSlotStatus status) => switch (status) {
    KantinSlotStatus.tersedia => const Color(0xFF315E3B),
    KantinSlotStatus.terisi => AppTheme.primary,
    KantinSlotStatus.pengajuan => const Color(0xFF835022),
    KantinSlotStatus.suspended => const Color(0xFF835022),
    KantinSlotStatus.nonaktif => AppTheme.textSecondary,
  };

  Widget _slotTile(KantinZone zone, KantinSlot slot) {
    final color = _slotColor(slot.status);
    final label = switch (slot.status) {
      KantinSlotStatus.pengajuan => 'Pengajuan',
      KantinSlotStatus.suspended => 'Suspend',
      _ => slot.status.label,
    };
    return Material(
      color: color.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: _canEdit ? () => _slotDetails(zone, slot) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
          child: Column(
            children: [
              Icon(Icons.storefront_outlined, color: color, size: 24),
              const SizedBox(height: 4),
              Text(
                'No. ${slot.nomor}',
                textAlign: TextAlign.center,
                style: AppTypography.cardTitle,
              ),
              const SizedBox(height: 3),
              Text(
                label,
                textAlign: TextAlign.center,
                style: AppTypography.caption.copyWith(color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _slotDetails(KantinZone zone, KantinSlot slot) async {
    if (!_canEdit) return;
    final occupied = _occupied(slot);
    final action = await showDialog<_SlotAction>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(slot.lokasi),
        scrollable: true,
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Status lokasi: ${slot.status.label}',
              style: AppTypography.body,
            ),
            const SizedBox(height: 6),
            Text('Status zona: ${slot.zoneActive ? 'Aktif' : 'Nonaktif'}'),
            Text('Status slot: ${slot.slotActive ? 'Aktif' : 'Nonaktif'}'),
            if (slot.namaKantin != null) ...[
              const SizedBox(height: 8),
              Text('Kantin: ${slot.namaKantin}'),
            ],
            if (occupied) ...[
              const SizedBox(height: 12),
              const Text(
                'Nomor dan status aktif slot yang ditempati atau dicadangkan tidak dapat diubah di sini.',
                style: AppTypography.description,
              ),
            ],
            if (!slot.zoneActive) ...[
              const SizedBox(height: 8),
              const Text(
                'Slot baru tersedia setelah zona aktif kembali dan tidak ada pengajuan atau kantin yang menempati.',
                style: AppTypography.description,
              ),
            ],
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: occupied
                  ? null
                  : () => Navigator.pop(dialogContext, _SlotAction.edit),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Ubah Nomor Slot'),
            ),
            TextButton.icon(
              onPressed: occupied && slot.slotActive
                  ? null
                  : () => Navigator.pop(dialogContext, _SlotAction.toggle),
              icon: Icon(
                slot.slotActive
                    ? Icons.pause_circle_outline
                    : Icons.play_circle_outline,
              ),
              label: Text(
                slot.slotActive ? 'Nonaktifkan Slot' : 'Aktifkan Slot',
              ),
            ),
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: AppTheme.error),
              onPressed: occupied
                  ? null
                  : () => Navigator.pop(dialogContext, _SlotAction.delete),
              icon: const Icon(Icons.delete_outline),
              label: const Text('Hapus Slot'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
    if (!mounted || action == null || !_canEdit) return;
    if (action == _SlotAction.edit) {
      await _editSlot(zone, slot);
    } else if (action == _SlotAction.toggle) {
      await _toggleSlot(slot);
    } else {
      await _deleteSlot(slot);
    }
  }
}

enum _SlotAction { edit, toggle, delete }

class _ZoneInput {
  final String nama;
  final String deskripsi;
  const _ZoneInput(this.nama, this.deskripsi);
}

class _ZoneDialog extends StatefulWidget {
  final KantinZone? zone;
  const _ZoneDialog({this.zone});
  @override
  State<_ZoneDialog> createState() => _ZoneDialogState();
}

class _ZoneDialogState extends State<_ZoneDialog> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _description;
  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.zone?.nama ?? '');
    _description = TextEditingController(text: widget.zone?.deskripsi ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.zone == null ? 'Tambah Zona' : 'Edit Zona'),
    scrollable: true,
    content: Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Nama zona',
              hintText: 'Contoh: Zona Tengah',
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Nama zona wajib diisi.'
                : null,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _description,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Deskripsi (opsional)',
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(
        onPressed: () {
          if (_form.currentState!.validate()) {
            Navigator.pop(
              context,
              _ZoneInput(_name.text.trim(), _description.text.trim()),
            );
          }
        },
        child: const Text('Simpan'),
      ),
    ],
  );
}

class _SlotDialog extends StatefulWidget {
  final KantinZone zone;
  final KantinSlot? slot;
  final int suggested;
  final Set<int> taken;
  const _SlotDialog({
    required this.zone,
    required this.slot,
    required this.suggested,
    required this.taken,
  });
  @override
  State<_SlotDialog> createState() => _SlotDialogState();
}

class _SlotDialogState extends State<_SlotDialog> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _number;
  @override
  void initState() {
    super.initState();
    _number = TextEditingController(
      text: '${widget.slot?.nomor ?? widget.suggested}',
    );
  }

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.slot == null ? 'Tambah Slot' : 'Ubah Nomor Slot'),
    scrollable: true,
    content: Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.zone.nama, style: AppTypography.cardTitle),
          const SizedBox(height: 12),
          TextFormField(
            controller: _number,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(labelText: 'Nomor slot'),
            validator: (value) {
              final number = int.tryParse(value ?? '');
              if (number == null || number < 1 || number > 2147483647) {
                return 'Masukkan nomor slot yang valid.';
              }
              if (widget.taken.contains(number)) {
                return 'Nomor ini sudah digunakan.';
              }
              return null;
            },
          ),
          if (!widget.zone.isActive) ...[
            const SizedBox(height: 12),
            const Text(
              'Zona sedang nonaktif. Slot tidak tersedia sampai zona diaktifkan.',
              style: AppTypography.caption,
            ),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(
        onPressed: () {
          if (_form.currentState!.validate()) {
            Navigator.pop(context, int.parse(_number.text));
          }
        },
        child: const Text('Simpan'),
      ),
    ],
  );
}
