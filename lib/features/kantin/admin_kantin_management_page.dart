import 'package:flutter/material.dart';
import 'admin_kantin_activity_page.dart';
import '../../core/app_typography.dart';
import '../../core/models/image_config.dart';
import '../../core/models/kantin_model.dart';
import '../../core/models/kantin_registration_status.dart';
import '../../core/route_names.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/kantin_management_service.dart';
import '../../core/theme.dart';
import '../../shared/app_background.dart';
import '../../shared/app_decorated_card.dart';
import '../../shared/app_drawer.dart';
import '../../shared/app_empty_state.dart';
import '../../shared/app_error_state.dart';
import '../../shared/app_header.dart';
import '../../shared/app_loading.dart';
import '../../shared/app_network_image.dart';

class AdminKantinManagementPage extends StatefulWidget {
  const AdminKantinManagementPage({super.key});
  @override
  State<AdminKantinManagementPage> createState() =>
      _AdminKantinManagementPageState();
}

class _AdminKantinManagementPageState extends State<AdminKantinManagementPage> {
  final _owner = AuthService.currentUser?.id;
  final _search = TextEditingController();
  List<KantinModel> _rows = [];
  bool _loading = true;
  String? _error;
  String _filter = 'Semua';
  int _request = 0;
  bool get _same => _owner != null && AuthService.currentUser?.id == _owner;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!_same || !mounted) {
      return;
    }
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await KantinManagementService.getList(_owner!);
      if (!mounted || !_same || request != _request) {
        return;
      }
      setState(() => _rows = rows);
    } catch (_) {
      if (mounted && request == _request) {
        setState(() {
          _rows = [];
          _error = 'Gagal memuat daftar kantin.';
        });
      }
    } finally {
      if (mounted && request == _request) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _open(KantinModel k) async {
    await Navigator.pushNamed(
      context,
      AppRoutes.adminKantinDetail,
      arguments: k.id,
    );
    if (mounted && _same) {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final rows = _rows
        .where(
          (k) =>
              (_filter == 'Semua' || k.status.value == _filter) &&
              '${k.nama} ${k.lokasi}'.toLowerCase().contains(query),
        )
        .toList();
    return Scaffold(
      appBar: AppHeader(
        title: const Text('Daftar Kantin'),
        actions: [
          IconButton(
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
            tooltip: 'Muat ulang',
          ),
        ],
      ),
      drawer: const AppDrawer(),
      body: AppBackground(
        variant: AppBackgroundVariant.abstractOverlay,
        overlayOpacity: .10,
        child: SafeArea(
          child: !_same
              ? const Center(child: Text('Sesi berubah.'))
              : _loading
              ? const AppLoading()
              : _error != null
              ? Center(
                  child: AppErrorState(message: _error!, onRetry: _load),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(20),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 860),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Kelola status kantin',
                              style: AppTypography.sectionTitle,
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Kantin terdaftar, nonaktif sementara dan riwayat kantin yang diarsipkan.',
                            ),
                            const SizedBox(height: 16),
                            TextField(
                              controller: _search,
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                prefixIcon: Icon(Icons.search),
                                hintText: 'Cari kantin atau lokasi',
                              ),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                for (final e in const {
                                  'Semua': 'Semua',
                                  'approved': 'Terdaftar',
                                  'suspended': 'Nonaktif sementara',
                                  'archived': 'Diarsipkan',
                                }.entries)
                                  ChoiceChip(
                                    label: Text(e.value),
                                    selected: _filter == e.key,
                                    onSelected: (_) =>
                                        setState(() => _filter = e.key),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              '${rows.length} kantin',
                              style: AppTypography.cardTitle,
                            ),
                            const SizedBox(height: 12),
                            if (rows.isEmpty)
                              const AppEmptyState(
                                icon: Icons.storefront_outlined,
                                title: 'Kantin Tidak Ditemukan',
                                description:
                                    'Belum ada kantin yang cocok dengan filter.',
                              ),
                            for (final k in rows) ...[
                              AppDecoratedCard(
                                showBorder: true,
                                padding: const EdgeInsets.all(12),
                                onTap: () => _open(k),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: AppNetworkImage(
                                        path: k.imageUrl,
                                        type: AppImageType.kantin,
                                        width: 76,
                                        height: 76,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            k.nama,
                                            style: AppTypography.cardTitle,
                                          ),
                                          Text(
                                            k.lokasi,
                                            style: AppTypography.description,
                                          ),
                                          Text(
                                            '${k.jamOperasional} WIB',
                                            style: AppTypography.caption,
                                          ),
                                          Text(
                                            k.status.label,
                                            style: AppTypography.caption
                                                .copyWith(
                                                  color: k.isApproved
                                                      ? AppTheme.success
                                                      : AppTheme.primary,
                                                ),
                                          ),
                                          if (k.isApproved)
                                            Text(k.operationalLabel),
                                        ],
                                      ),
                                    ),
                                    const Icon(
                                      Icons.chevron_right,
                                      color: AppTheme.primary,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],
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
}

class AdminKantinManagementDetailPage extends StatefulWidget {
  const AdminKantinManagementDetailPage({super.key});
  @override
  State<AdminKantinManagementDetailPage> createState() =>
      _AdminKantinManagementDetailPageState();
}

class _AdminKantinManagementDetailPageState
    extends State<AdminKantinManagementDetailPage> {
  final _owner = AuthService.currentUser?.id;
  String? _id;
  bool _initialized = false;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  KantinManagementData? _data;
  bool get _same => _owner != null && AuthService.currentUser?.id == _owner;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) {
      return;
    }
    _initialized = true;
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is String && args.isNotEmpty) {
      _id = args;
    }
    _load();
  }

  Future<void> _load() async {
    if (!mounted || !_same) {
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _data = null;
    });
    try {
      if (_id == null) {
        throw StateError('ID kantin tidak tersedia.');
      }
      final data = await KantinManagementService.getDetail(_owner!, _id!);
      if (mounted && _same) {
        setState(() => _data = data);
      }
    } catch (_) {
      if (mounted && _same) {
        setState(() => _error = 'Gagal memuat detail atau ringkasan kantin.');
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _change(KantinManagementAction action) async {
    final data = _data;
    if (_busy || _loading || !_same || data == null) {
      return;
    }
    setState(() => _busy = true);
    try {
      final reason = await showDialog<String>(
        context: context,
        builder: (_) =>
            _ManagementDialog(action: action, name: data.detail.kantin.nama),
      );
      if (reason == null || !mounted || !_same) {
        return;
      }
      await KantinManagementService.change(
        owner: _owner!,
        expected: data.detail.kantin,
        action: action,
        reason: reason,
      );
      if (!mounted || !_same) {
        return;
      }
      await _load();
      if (mounted && _same) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Perubahan status dikirim. Periksa status terbaru.'),
          ),
        );
      }
    } catch (_) {
      if (mounted && _same) {
        await _load();
        if (mounted && _same) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Perubahan belum dapat dipastikan. Periksa status dan transaksi terbaru.',
              ),
            ),
          );
        }
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppHeader(
      title: const Text('Detail Kantin'),
      actions: [
        IconButton(
          onPressed: _busy || _loading ? null : _load,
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
            : _loading
            ? const AppLoading()
            : _data == null
            ? Center(
                child: AppErrorState(
                  message: _error ?? 'Data tidak tersedia.',
                  onRetry: _load,
                ),
              )
            : RefreshIndicator(
                onRefresh: () async {
                  if (!_busy) {
                    await _load();
                  }
                },
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(20),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 680),
                      child: _content(_data!),
                    ),
                  ),
                ),
              ),
      ),
    ),
  );
  Widget _content(KantinManagementData data) {
    final k = data.detail.kantin;
    final p = data.detail.applicant;
    final active =
        k.isApproved || k.status == KantinRegistrationStatus.suspended;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_busy) const LinearProgressIndicator(),
        AppDecoratedCard(
          showBorder: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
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
              Text(
                k.status.label,
                style: AppTypography.body.copyWith(
                  color: k.isApproved ? AppTheme.success : AppTheme.primary,
                ),
              ),
              if (k.isApproved) Text(k.operationalLabel),
              const SizedBox(height: 8),
              Text(k.deskripsi),
              const Divider(),
              _info('Lokasi', k.lokasi),
              _info('Jam operasional', '${k.jamOperasional} WIB'),
              if (k.status == KantinRegistrationStatus.suspended)
                _info('Alasan suspend', k.alasanSuspend),
              if (k.status == KantinRegistrationStatus.archived)
                _info('Alasan arsip', k.alasanArsip),
            ],
          ),
        ),
        const SizedBox(height: 16),
        AppDecoratedCard(
          showBorder: true,
          onTap: _busy
              ? null
              : () {
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          AdminKantinActivityPage(kantinId: k.id, name: k.nama),
                    ),
                  );
                },
          child: Row(
            children: [
              const Icon(Icons.history_rounded, color: AppTheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Riwayat Aktivitas Kantin',
                      style: AppTypography.cardTitle,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Lihat perubahan status dan informasi kantin.',
                      style: AppTypography.caption,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppTheme.primary),
            ],
          ),
        ),
        const SizedBox(height: 16),
        AppDecoratedCard(
          showBorder: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Informasi Pemilik', style: AppTypography.sectionTitle),
              const SizedBox(height: 12),
              Row(
                children: [
                  ClipOval(
                    child: AppNetworkImage(
                      path: p.imageUrl,
                      type: AppImageType.profile,
                      width: 56,
                      height: 56,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(p.displayName, style: AppTypography.cardTitle),
                  ),
                ],
              ),
              const Divider(),
              _info('Username', p.username),
              _info('Email', p.email),
              _info('Identitas', p.identityLabel),
              if (p.isMahasiswa || p.npm != null) _info('NPM', p.npm),
              _info('Nomor HP', p.nomorHp),
              _info('Role', p.roleLabel),
              _info(
                'Kelengkapan profil',
                p.profileCompleted ? 'Lengkap' : 'Belum lengkap',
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
              Text('Ringkasan Transaksi', style: AppTypography.sectionTitle),
              const SizedBox(height: 12),
              _info('Pesanan aktif', '${data.activeOrders}'),
              _info('Refund menunggu', '${data.pendingRefunds}'),
              if (active && !data.canArchive)
                const Text(
                  'Archive belum diizinkan. Pastikan seluruh pesanan aktif dan refund selesai.',
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (k.isApproved)
          OutlinedButton.icon(
            onPressed: _busy
                ? null
                : () => _change(KantinManagementAction.suspend),
            icon: const Icon(Icons.pause_circle_outline),
            label: const Text('Nonaktifkan Sementara'),
          ),
        if (k.status == KantinRegistrationStatus.suspended)
          FilledButton.icon(
            onPressed: _busy
                ? null
                : () => _change(KantinManagementAction.reactivate),
            icon: const Icon(Icons.play_circle_outline),
            label: const Text('Aktifkan Kembali'),
          ),
        if (active) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _busy || !data.canArchive
                ? null
                : () => _change(KantinManagementAction.archive),
            style: OutlinedButton.styleFrom(foregroundColor: AppTheme.error),
            icon: const Icon(Icons.archive_outlined),
            label: const Text('Hentikan Operasional Permanen'),
          ),
        ] else
          const Text(
            'Tidak ada tindakan operasional yang tersedia untuk status ini.',
            textAlign: TextAlign.center,
          ),
      ],
    );
  }

  Widget _info(String label, String? value) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTypography.caption),
        SelectableText(
          value == null || value.trim().isEmpty ? 'Belum tersedia' : value,
        ),
      ],
    ),
  );
}

class _ManagementDialog extends StatefulWidget {
  final KantinManagementAction action;
  final String name;
  const _ManagementDialog({required this.action, required this.name});
  @override
  State<_ManagementDialog> createState() => _ManagementDialogState();
}

class _ManagementDialogState extends State<_ManagementDialog> {
  final _reason = TextEditingController();
  final _form = GlobalKey<FormState>();
  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final action = widget.action;
    final title = switch (action) {
      KantinManagementAction.suspend => 'Nonaktifkan sementara?',
      KantinManagementAction.reactivate => 'Aktifkan kembali?',
      KantinManagementAction.archive => 'Hentikan operasional permanen?',
    };
    final description = switch (action) {
      KantinManagementAction.suspend =>
        'Kantin ditutup, slot tetap ditahan, dan pesanan lama tetap perlu diselesaikan.',
      KantinManagementAction.reactivate =>
        'Kantin kembali terdaftar dalam keadaan tutup.',
      KantinManagementAction.archive =>
        'Slot dilepas dan riwayat transaksi dipertahankan. Kantin ini tidak dapat diaktifkan kembali. Pemilik kembali menjadi pembeli jika tidak memiliki kantin aktif.',
    };
    return AlertDialog(
      scrollable: true,
      title: Text(title),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${widget.name}\n\n$description'),
            if (action != KantinManagementAction.reactivate) ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: _reason,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Alasan *'),
                validator: (v) => v == null || v.trim().isEmpty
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
          onPressed: () {
            if (_form.currentState?.validate() == true) {
              Navigator.pop(context, _reason.text.trim());
            }
          },
          child: const Text('Konfirmasi'),
        ),
      ],
    );
  }
}
