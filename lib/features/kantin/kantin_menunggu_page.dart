import 'package:flutter/material.dart';
import '../../core/app_gradients.dart';
import '../../core/app_typography.dart';
import '../../core/models/image_config.dart';
import '../../core/models/kantin_model.dart';
import '../../core/models/kantin_registration_status.dart';
import '../../core/route_names.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/kantin_application_service.dart';
import '../../core/services/kantin_service.dart';
import '../../core/theme.dart';
import '../../shared/app_background.dart';
import '../../shared/app_decorated_card.dart';
import '../../shared/app_error_state.dart';
import '../../shared/app_header.dart';
import '../../shared/app_loading.dart';
import '../../shared/app_network_image.dart';

class KantinMenungguPage extends StatefulWidget {
  const KantinMenungguPage({super.key});
  @override
  State<KantinMenungguPage> createState() => _KantinMenungguPageState();
}

class _KantinMenungguPageState extends State<KantinMenungguPage> {
  final _owner = AuthService.currentUser?.id;
  KantinModel? _kantin;
  bool _loading = true;
  String? _error;
  bool get _sameUser => _owner != null && AuthService.currentUser?.id == _owner;
  String? _referenceId;
  bool _initialized = false;
  bool _canReapply = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is String) _referenceId = args;
    _load();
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
      final profile = await AuthService.getCurrentProfile();
      if (!mounted || !_sameUser) return;
      final matches = rows.where((k) => k.id == _referenceId);
      final selected = _referenceId == null
          ? current
          : (matches.isEmpty ? null : matches.first);
      setState(() {
        _kantin = selected;
        _canReapply =
            profile['role'] == 'user' &&
            (selected == null
                ? _referenceId == null
                : selected.id == current?.id);
        if (_referenceId != null && selected == null) {
          _error = 'Data kantin terkait tidak ditemukan.';
        }
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _kantin = null;
          _error = 'Gagal memuat status pengajuan. Periksa koneksi internet.';
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _home() =>
      Navigator.pushNamedAndRemoveUntil(context, AppRoutes.home, (_) => false);
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppHeader(
      title: const Text('Status Pengajuan'),
      actions: [
        IconButton(
          onPressed: _loading ? null : _load,
          tooltip: 'Perbarui status',
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: AppBackground(
      variant: AppBackgroundVariant.abstractOverlay,
      child: SafeArea(
        child: !_sameUser
            ? const Center(child: Text('Sesi pengguna berubah.'))
            : _loading
            ? const AppLoading()
            : _error != null
            ? SingleChildScrollView(
                child: AppErrorState(message: _error!, onRetry: _load),
              )
            : RefreshIndicator(
                onRefresh: _load,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(20),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 600),
                      child: _content(),
                    ),
                  ),
                ),
              ),
      ),
    ),
  );
  Widget _content() {
    final k = _kantin;
    final status = k?.status;
    final retry =
        _canReapply &&
        (status == KantinRegistrationStatus.rejected ||
            status == KantinRegistrationStatus.archived ||
            k == null);
    final title = switch (status) {
      KantinRegistrationStatus.pending => 'Pengajuan Terkirim',
      KantinRegistrationStatus.approved => 'Pengajuan Disetujui',
      KantinRegistrationStatus.rejected => 'Pengajuan Ditolak',
      KantinRegistrationStatus.suspended => 'Kantin Nonaktif Sementara',
      KantinRegistrationStatus.archived => 'Kantin Berhenti Beroperasi',
      null => 'Belum Ada Pengajuan',
    };
    final description = switch (status) {
      KantinRegistrationStatus.pending =>
        'Pengajuan sedang diperiksa admin. Kamu tetap bisa memesan makanan. Slot pilihanmu sudah dicadangkan.',
      KantinRegistrationStatus.approved =>
        'Kembali ke Beranda untuk memuat hak akses penjual terbaru.',
      KantinRegistrationStatus.rejected =>
        'Perbaiki informasi pengajuan dan pilih slot yang masih tersedia.',
      KantinRegistrationStatus.suspended =>
        'Hubungi admin untuk informasi operasional kantin.',
      KantinRegistrationStatus.archived => 'Kamu dapat mengajukan kantin baru.',
      null => 'Mulai pengajuan untuk menjadi penjual.',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppDecoratedCard(
          variant: status == KantinRegistrationStatus.approved
              ? AppCardVariant.sage
              : status == KantinRegistrationStatus.pending
              ? AppCardVariant.peach
              : AppCardVariant.blush,
          showAbstract: true,
          child: Column(
            children: [
              Icon(
                status == KantinRegistrationStatus.approved
                    ? Icons.check_circle_outline
                    : status == KantinRegistrationStatus.pending
                    ? Icons.hourglass_top_rounded
                    : Icons.info_outline,
                size: 62,
                color: AppTheme.primary,
              ),
              const SizedBox(height: 12),
              Text(
                title,
                style: AppTypography.pageTitle,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(description, textAlign: TextAlign.center),
            ],
          ),
        ),
        if (k != null) ...[
          const SizedBox(height: 20),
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
                Text(k.nama, style: AppTypography.sectionTitle),
                Text(k.status.label),
                const SizedBox(height: 8),
                Text(k.deskripsi),
                const SizedBox(height: 8),
                Text(k.lokasi),
                Text('${k.jamOperasional} WIB'),
                if (status == KantinRegistrationStatus.rejected) ...[
                  const Divider(),
                  Text(
                    'Alasan penolakan: ${k.alasanPenolakan ?? 'Tidak tersedia'}',
                  ),
                ],
                if (status == KantinRegistrationStatus.suspended &&
                    k.alasanSuspend != null)
                  Text('Alasan: ${k.alasanSuspend}'),
                if (status == KantinRegistrationStatus.archived &&
                    k.alasanArsip != null)
                  Text('Alasan: ${k.alasanArsip}'),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        if (retry) ...[
          FilledButton(
            onPressed: () =>
                Navigator.pushReplacementNamed(context, AppRoutes.kantinDaftar),
            child: Text(k == null ? 'Daftar Jadi Penjual' : 'Ajukan Kembali'),
          ),
          const SizedBox(height: 8),
        ],
        OutlinedButton(
          onPressed: _home,
          child: const Text('Kembali ke Beranda'),
        ),
      ],
    );
  }
}
