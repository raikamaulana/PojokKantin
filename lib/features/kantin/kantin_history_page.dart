import 'package:flutter/material.dart';
import '../../core/app_typography.dart';
import '../../core/models/image_config.dart';
import '../../core/models/kantin_model.dart';
import '../../core/models/kantin_registration_status.dart';
import '../../core/route_names.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/kantin_service.dart';
import '../../shared/app_background.dart';
import '../../shared/app_decorated_card.dart';
import '../../shared/app_empty_state.dart';
import '../../shared/app_error_state.dart';
import '../../shared/app_header.dart';
import '../../shared/app_loading.dart';
import '../../shared/app_network_image.dart';

class KantinHistoryPage extends StatefulWidget {
  const KantinHistoryPage({super.key});
  @override
  State<KantinHistoryPage> createState() => _KantinHistoryPageState();
}

class _KantinHistoryPageState extends State<KantinHistoryPage> {
  final _owner = AuthService.currentUser?.id;
  List<KantinModel> _rows = [];
  String? _error;
  bool _loading = true;
  int _request = 0;
  bool get _same => _owner != null && AuthService.currentUser?.id == _owner;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted || !_same) {
      return;
    }
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await KantinService.getMyKantins();
      if (!mounted || !_same || request != _request) {
        return;
      }
      final history =
          rows
              .where(
                (k) =>
                    k.ownerId == _owner &&
                    k.status == KantinRegistrationStatus.archived,
              )
              .toList()
            ..sort(
              (a, b) => (b.archivedAt ?? DateTime.utc(1970)).compareTo(
                a.archivedAt ?? DateTime.utc(1970),
              ),
            );
      setState(() => _rows = history);
    } catch (_) {
      if (mounted && request == _request) {
        setState(() {
          _rows = [];
          _error = 'Gagal memuat riwayat kantin.';
        });
      }
    } finally {
      if (mounted && request == _request) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppHeader(
      title: const Text('Riwayat Kantin'),
      actions: [
        IconButton(
          onPressed: _loading ? null : _load,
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
                      constraints: const BoxConstraints(maxWidth: 680),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Kantin yang pernah kamu kelola dan telah berhenti beroperasi.',
                          ),
                          const SizedBox(height: 16),
                          if (_rows.isEmpty)
                            const AppEmptyState(
                              icon: Icons.history,
                              title: 'Belum Ada Riwayat Kantin',
                              description:
                                  'Kantin yang diarsipkan akan tampil di sini.',
                            ),
                          for (final k in _rows) ...[
                            AppDecoratedCard(
                              showBorder: true,
                              onTap: () async {
                                await Navigator.pushNamed(
                                  context,
                                  AppRoutes.kantinMenunggu,
                                  arguments: k.id,
                                );
                                if (mounted && _same) {
                                  await _load();
                                }
                              },
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: AppNetworkImage(
                                      path: k.imageUrl,
                                      type: AppImageType.kantin,
                                      width: 72,
                                      height: 72,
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
                                        Text(k.status.label),
                                        Text(
                                          k.lokasi,
                                          style: AppTypography.description,
                                        ),
                                        if (k.alasanArsip != null)
                                          Text(
                                            k.alasanArsip!,
                                            style: AppTypography.caption,
                                          ),
                                      ],
                                    ),
                                  ),
                                  const Icon(Icons.chevron_right),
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
