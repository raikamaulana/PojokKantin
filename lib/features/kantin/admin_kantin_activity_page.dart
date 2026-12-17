import 'package:flutter/material.dart';
import '../../core/app_typography.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/supabase_service.dart';
import '../../core/theme.dart';
import '../../shared/app_background.dart';
import '../../shared/app_decorated_card.dart';
import '../../shared/app_empty_state.dart';
import '../../shared/app_error_state.dart';
import '../../shared/app_header.dart';
import '../../shared/app_loading.dart';

class AdminKantinActivityPage extends StatefulWidget {
  final String kantinId;
  final String name;
  const AdminKantinActivityPage({
    super.key,
    required this.kantinId,
    required this.name,
  });

  @override
  State<AdminKantinActivityPage> createState() =>
      _AdminKantinActivityPageState();
}

class _AdminKantinActivityPageState extends State<AdminKantinActivityPage> {
  final _owner = AuthService.currentUser?.id;
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;
  bool _more = false;
  String? _error;
  int _request = 0;
  bool get _same => _owner != null && AuthService.currentUser?.id == _owner;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool more = false}) async {
    if (!mounted || !_same) {
      return;
    }
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final profile = await AuthService.getCurrentProfile();
      if (!_same || profile['id'] != _owner || profile['role'] != 'admin') {
        throw StateError('Akses admin diperlukan.');
      }
      final result = await SupabaseService.client.rpc(
        'get_kantin_activity_logs',
        params: {
          'p_kantin_id': widget.kantinId,
          'p_limit': 51,
          'p_offset': more ? _rows.length : 0,
        },
      );
      if (!mounted || !_same || request != _request) {
        return;
      }
      if (result is! List) {
        throw const FormatException('Respons tidak valid.');
      }
      final page = result
          .map((r) => Map<String, dynamic>.from(r as Map))
          .toList();
      final next = <String, Map<String, dynamic>>{
        if (more)
          for (final r in _rows) r['id'] as String: r,
        for (final r in page.take(50)) r['id'] as String: r,
      };
      setState(() {
        _rows = next.values.toList();
        _more = page.length > 50;
      });
    } catch (_) {
      if (mounted && _same && request == _request) {
        setState(() {
          _rows = [];
          _more = false;
          _error = 'Gagal memuat riwayat aktivitas.';
        });
      }
    } finally {
      if (mounted && request == _request) {
        setState(() => _loading = false);
      }
    }
  }

  String _date(dynamic value) {
    final parsed = DateTime.tryParse(value?.toString() ?? '');
    if (parsed == null) {
      return 'Waktu tidak tersedia';
    }
    final d = parsed.toUtc().add(const Duration(hours: 7));
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year} • ${two(d.hour)}:${two(d.minute)} WIB';
  }

  String _title(Map<String, dynamic> r) => switch (r['event_type']) {
    'submitted' => 'Pengajuan dibuat',
    'resubmitted' => 'Pengajuan ulang',
    'approved' => 'Pengajuan disetujui',
    'rejected' => 'Pengajuan ditolak',
    'suspended' => 'Dinonaktifkan sementara',
    'reactivated' => 'Diaktifkan kembali',
    'archived' => 'Operasional dihentikan',
    'profile_updated' => 'Informasi kantin diperbarui',
    'legacy_submission' => 'Pengajuan terakhir tercatat',
    'legacy_review' => 'Keputusan pengajuan tercatat',
    'legacy_suspend' => 'Penonaktifan terakhir tercatat',
    'legacy_archive' => 'Penghentian operasional tercatat',
    'legacy_baseline' => 'Kondisi saat migrasi',
    'created' => 'Data kantin dibuat',
    'status_changed' => 'Status kantin berubah',
    'request_submitted' => 'Permintaan status diajukan',
    'request_approved' => 'Permintaan status disetujui',
    'request_rejected' => 'Permintaan status ditolak',
    'request_cancelled' => 'Permintaan status ditutup',
    'request_cs_verified' => 'Komunikasi CS diverifikasi',
    _ => 'Aktivitas kantin',
  };

  String _status(dynamic s) => switch (s) {
    'pending' => 'Menunggu persetujuan',
    'approved' => 'Terdaftar',
    'rejected' => 'Ditolak',
    'suspended' => 'Nonaktif sementara',
    'archived' => 'Berhenti beroperasi',
    _ => 'Tidak tersedia',
  };

  Widget _event(Map<String, dynamic> r) {
    final metadata = r['metadata'];
    final fields = metadata is Map ? metadata['changed_fields'] : null;
    final actor = r['actor_name']?.toString().trim();
    final role = r['actor_role']?.toString();
    final old = r['old_status'];
    final status = r['new_status'];
    final reason = r['reason']?.toString().trim();
    return AppDecoratedCard(
      showBorder: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CircleAvatar(
            backgroundColor: AppTheme.tint,
            child: Icon(Icons.history_rounded, color: AppTheme.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_title(r), style: AppTypography.cardTitle),
                Text(_date(r['created_at']), style: AppTypography.caption),
                const SizedBox(height: 8),
                if (r['is_backfill'] == true)
                  const Text(
                    'Catatan migrasi • riwayat lama terbatas',
                    style: AppTypography.caption,
                  ),
                if (status != null)
                  Text(
                    old != null && old != status
                        ? '${_status(old)} → ${_status(status)}'
                        : _status(status),
                  ),
                if (reason != null && reason.isNotEmpty)
                  Text('Alasan: $reason'),
                if (fields is List && fields.isNotEmpty)
                  Text('Perubahan: ${fields.join(', ')}'),
                const Divider(),
                Text(
                  'Oleh: ${actor != null && actor.isNotEmpty ? actor : (r['actor_id'] == null ? 'Tidak tercatat / sistem' : 'Akun tercatat (nama tidak tersedia)')}${role == null ? '' : ' ($role)'}',
                  style: AppTypography.caption,
                ),
                if (r['actor_id'] != null)
                  SelectableText(
                    'ID: ${r['actor_id']}',
                    style: AppTypography.caption,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppHeader(
      title: const Text('Riwayat Aktivitas'),
      actions: [
        IconButton(
          onPressed: _loading ? null : () => _load(),
          icon: const Icon(Icons.refresh),
          tooltip: 'Muat ulang',
        ),
      ],
    ),
    body: AppBackground(
      variant: AppBackgroundVariant.abstractOverlay,
      overlayOpacity: .10,
      child: SafeArea(
        child: !_same
            ? const Center(child: Text('Sesi berubah.'))
            : _error != null
            ? Center(
                child: SingleChildScrollView(
                  child: AppErrorState(
                    message: _error!,
                    onRetry: () => _load(),
                  ),
                ),
              )
            : _loading && _rows.isEmpty
            ? const AppLoading()
            : RefreshIndicator(
                onRefresh: () => _load(),
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(20),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 680),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(widget.name, style: AppTypography.pageTitle),
                          const SizedBox(height: 8),
                          const Text(
                            'Aktivitas terbaru hingga terlama. Catatan sebelum migrasi hanya berasal dari data yang masih tersedia.',
                          ),
                          const SizedBox(height: 16),
                          if (_loading) const LinearProgressIndicator(),
                          if (_rows.isEmpty)
                            const AppEmptyState(
                              icon: Icons.history,
                              title: 'Belum Ada Aktivitas',
                              description:
                                  'Aktivitas kantin akan tercatat di sini.',
                            ),
                          for (final r in _rows) ...[
                            _event(r),
                            const SizedBox(height: 12),
                          ],
                          if (_more)
                            OutlinedButton(
                              onPressed: _loading
                                  ? null
                                  : () => _load(more: true),
                              child: const Text('Muat Lebih Banyak'),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
      ),
    ),
  );
}
