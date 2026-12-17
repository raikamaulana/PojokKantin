import 'package:flutter/material.dart';

import '../../core/app_gradients.dart';
import '../../core/app_typography.dart';
import '../../core/models/image_config.dart';
import '../../core/models/kantin_registration_status.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/kantin_review_service.dart';
import '../../core/theme.dart';
import '../../shared/app_background.dart';
import '../../shared/app_decorated_card.dart';
import '../../shared/app_error_state.dart';
import '../../shared/app_header.dart';
import '../../shared/app_loading.dart';
import '../../shared/app_network_image.dart';

class AdminPengajuanDetailPage extends StatefulWidget {
  const AdminPengajuanDetailPage({super.key});

  @override
  State<AdminPengajuanDetailPage> createState() =>
      _AdminPengajuanDetailPageState();
}

class _AdminPengajuanDetailPageState extends State<AdminPengajuanDetailPage> {
  final _owner = AuthService.currentUser?.id;
  String? _kantinId;
  KantinReviewData? _data;
  bool _initialized = false;
  bool _loading = false;
  bool _busy = false;
  String? _error;
  bool get _sameUser => _owner != null && AuthService.currentUser?.id == _owner;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) {
      return;
    }
    _initialized = true;
    final arg = ModalRoute.of(context)?.settings.arguments;
    if (arg is String && arg.trim().isNotEmpty) {
      _kantinId = arg;
      _load();
    } else {
      _error = 'ID pengajuan tidak tersedia.';
    }
  }

  Future<void> _load() async {
    if (_loading || !_sameUser || _kantinId == null) {
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _data = null;
    });
    try {
      final data = await KantinReviewService.getDetail(_owner!, _kantinId!);
      if (!mounted || !_sameUser) {
        return;
      }
      setState(() => _data = data);
    } catch (_) {
      if (mounted && _sameUser) {
        setState(
          () => _error =
              'Gagal memuat pengajuan atau profil pemohon. Periksa koneksi dan hak akses.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _review(bool approve) async {
    final data = _data;
    if (_busy ||
        _loading ||
        !_sameUser ||
        data == null ||
        data.kantin.status != KantinRegistrationStatus.pending) {
      return;
    }
    setState(() => _busy = true);
    try {
      final reason = await showDialog<String>(
        context: context,
        builder: (_) => _ReviewDialog(approve: approve, name: data.kantin.nama),
      );
      if (!mounted || !_sameUser || reason == null) {
        return;
      }
      await KantinReviewService.review(
        adminId: _owner!,
        expected: data.kantin,
        approved: approve,
        reason: reason,
      );
      if (!mounted || !_sameUser) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            approve
                ? 'Pengajuan berhasil disetujui.'
                : 'Pengajuan berhasil ditolak.',
          ),
        ),
      );
      await _load();
    } catch (_) {
      if (mounted && _sameUser) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Keputusan belum dapat dikonfirmasi. Periksa status terbaru sebelum mencoba lagi.',
            ),
          ),
        );
        await _load();
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppHeader(
          title: const Text('Detail Pengajuan'),
          actions: [
            IconButton(
              tooltip: 'Muat ulang',
              onPressed: _loading || _busy || _kantinId == null ? null : _load,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: AppBackground(
          variant: AppBackgroundVariant.abstractOverlay,
          overlayOpacity: 0.10,
          child: SafeArea(
            child: !_sameUser
                ? const Center(child: Text('Sesi pengguna berubah.'))
                : _loading
                ? const AppLoading(message: 'Memuat detail pengajuan...')
                : data == null
                ? SingleChildScrollView(
                    child: AppErrorState(
                      message: _error ?? 'Pengajuan tidak tersedia.',
                      onRetry: _kantinId == null ? null : _load,
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _busy ? () async {} : _load,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(20),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 680),
                          child: _content(data),
                        ),
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _content(KantinReviewData data) {
    final k = data.kantin;
    final p = data.applicant;
    final pending = k.status == KantinRegistrationStatus.pending;
    final color = switch (k.status) {
      KantinRegistrationStatus.approved => AppTheme.success,
      KantinRegistrationStatus.pending => const Color(0xFF835022),
      KantinRegistrationStatus.rejected => AppTheme.error,
      _ => AppTheme.textSecondary,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppDecoratedCard(
          variant: pending
              ? AppCardVariant.peach
              : k.isApproved
              ? AppCardVariant.sage
              : AppCardVariant.blush,
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(
                pending
                    ? Icons.hourglass_top_rounded
                    : k.isApproved
                    ? Icons.check_circle_outline
                    : Icons.info_outline,
                color: color,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  k.status.label,
                  style: AppTypography.cardTitle.copyWith(color: color),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        AppDecoratedCard(
          showBorder: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Informasi Pemohon',
                style: AppTypography.sectionTitle,
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  ClipOval(
                    child: AppNetworkImage(
                      path: p.imageUrl,
                      type: AppImageType.profile,
                      width: 64,
                      height: 64,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.displayName, style: AppTypography.cardTitle),
                        Text(
                          p.username == null
                              ? 'Username belum tersedia'
                              : '@${p.username}',
                          style: AppTypography.description,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const Divider(height: 28),
              _info(Icons.email_outlined, 'Email', p.email),
              _info(Icons.badge_outlined, 'Identitas', p.identityLabel),
              if (p.npm != null || p.isMahasiswa)
                _info(Icons.school_outlined, 'NPM', p.npm),
              _info(Icons.phone_outlined, 'Nomor HP', p.nomorHp),
              _info(Icons.shield_outlined, 'Role saat ini', p.roleLabel),
              _info(
                Icons.verified_user_outlined,
                'Kelengkapan profil',
                p.profileCompleted ? 'Lengkap' : 'Belum lengkap',
              ),
              const Text(
                'Informasi di atas adalah profil pemohon saat ini.',
                style: AppTypography.caption,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        AppDecoratedCard(
          showBorder: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Informasi Kantin', style: AppTypography.sectionTitle),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: AppNetworkImage(
                    path: k.imageUrl,
                    type: AppImageType.kantin,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(k.nama, style: AppTypography.pageTitle),
              const SizedBox(height: 8),
              Text(k.deskripsi, style: AppTypography.body),
              const Divider(height: 28),
              _info(Icons.location_on_outlined, 'Lokasi', k.lokasi),
              _info(
                Icons.schedule,
                'Jam operasional',
                '${k.jamOperasional} WIB',
              ),
              _info(
                Icons.calendar_today_outlined,
                'Waktu pengajuan',
                _date(k.submittedAt ?? k.createdAt),
              ),
              if (k.reviewedAt != null)
                _info(
                  Icons.fact_check_outlined,
                  'Waktu keputusan',
                  _date(k.reviewedAt),
                ),
              if (k.alasanPenolakan != null)
                _info(
                  Icons.info_outline,
                  'Alasan penolakan',
                  k.alasanPenolakan,
                ),
              if (k.alasanSuspend != null)
                _info(Icons.info_outline, 'Alasan suspend', k.alasanSuspend),
              if (k.alasanArsip != null)
                _info(Icons.info_outline, 'Alasan penghentian', k.alasanArsip),
            ],
          ),
        ),
        const SizedBox(height: 20),
        if (pending) ...[
          if (_busy) const LinearProgressIndicator(),
          FilledButton.icon(
            onPressed: _busy ? null : () => _review(true),
            icon: const Icon(Icons.check_circle_outline),
            label: const Text('Setujui Pengajuan'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _review(false),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppTheme.error,
              side: const BorderSide(color: AppTheme.error),
            ),
            icon: const Icon(Icons.cancel_outlined),
            label: const Text('Tolak Pengajuan'),
          ),
        ] else
          const Text(
            'Pengajuan ini sudah diputuskan. Tidak ada tindakan review yang tersedia.',
            textAlign: TextAlign.center,
            style: AppTypography.description,
          ),
      ],
    );
  }

  Widget _info(IconData icon, String label, String? value) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: AppTheme.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: AppTypography.caption.copyWith(
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 3),
              SelectableText(
                value == null || value.trim().isEmpty
                    ? 'Belum tersedia'
                    : value,
                style: AppTypography.body,
              ),
            ],
          ),
        ),
      ],
    ),
  );

  String _date(DateTime? value) {
    if (value == null) {
      return 'Belum tersedia';
    }
    final d = value.toUtc().add(const Duration(hours: 7));
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year} • ${two(d.hour)}:${two(d.minute)} WIB';
  }
}

class _ReviewDialog extends StatefulWidget {
  final bool approve;
  final String name;
  const _ReviewDialog({required this.approve, required this.name});

  @override
  State<_ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<_ReviewDialog> {
  final _formKey = GlobalKey<FormState>();
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(widget.approve ? 'Setujui pengajuan?' : 'Tolak pengajuan?'),
    content: Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.approve
                ? '${widget.name} akan terdaftar, slot menjadi terisi, dan pemohon memperoleh akses penjual. Kantin tetap tutup hingga penjual membukanya.'
                : '${widget.name} akan ditolak. Slot dilepas dan pemohon dapat mengajukan kembali. Alasan akan terlihat oleh pemohon.',
          ),
          if (!widget.approve) ...[
            const SizedBox(height: 16),
            TextFormField(
              controller: _reason,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Alasan penolakan'),
              validator: (value) => (value?.trim().isEmpty ?? true)
                  ? 'Alasan wajib diisi.'
                  : null,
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
        style: widget.approve
            ? null
            : FilledButton.styleFrom(
                backgroundColor: AppTheme.error,
                foregroundColor: Colors.white,
              ),
        onPressed: () {
          if (_formKey.currentState?.validate() == true) {
            Navigator.pop(context, widget.approve ? '' : _reason.text.trim());
          }
        },
        child: Text(widget.approve ? 'Setujui' : 'Tolak'),
      ),
    ],
  );
}
