import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/app_gradients.dart';
import '../../core/app_typography.dart';
import '../../core/models/image_config.dart';
import '../../core/models/kantin_registration_status.dart';
import '../../core/notifiers/profile_notifier.dart';
import '../../core/route_names.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/kantin_profile_service.dart';
import '../../core/theme.dart';
import '../../shared/app_background.dart';
import '../../shared/app_decorated_card.dart';
import '../../shared/app_drawer.dart';
import '../../shared/app_error_state.dart';
import '../../shared/app_header.dart';
import '../../shared/app_loading.dart';
import '../../shared/app_network_image.dart';
import '../../shared/kantin_bottom_nav.dart';
import '../../shared/notification_bell.dart';

class KantinProfilPage extends StatefulWidget {
  const KantinProfilPage({super.key});
  @override
  State<KantinProfilPage> createState() => _KantinProfilPageState();
}

class _KantinProfilPageState extends State<KantinProfilPage>
    with WidgetsBindingObserver {
  final _owner = AuthService.currentUser?.id;
  KantinProfileData? _data;
  bool _loading = true;
  int _request = 0;
  StreamSubscription<dynamic>? _auth;
  bool get _sameUser => _owner != null && AuthService.currentUser?.id == _owner;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ProfileNotifier.revision.addListener(_refresh);
    KantinProfileService.revision.addListener(_refresh);
    _auth = AuthService.authStateChanges.listen((_) {
      if (mounted && !_sameUser) {
        _request++;
        setState(() {
          _data = null;
          _loading = false;
        });
      }
    }, onError: (Object _) {});
    _refresh();
  }

  @override
  void dispose() {
    _auth?.cancel();
    ProfileNotifier.revision.removeListener(_refresh);
    KantinProfileService.revision.removeListener(_refresh);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refresh();
    }
  }

  void _refresh() {
    unawaited(_load());
  }

  Future<void> _load() async {
    if (!mounted || !_sameUser) {
      return;
    }
    final request = ++_request;
    setState(() => _loading = true);
    try {
      final data = await KantinProfileService.getProfile(_owner!);
      if (mounted && _sameUser && request == _request) {
        setState(() => _data = data);
      }
    } catch (_) {
      if (mounted && request == _request) {
        setState(() => _data = null);
      }
    } finally {
      if (mounted && request == _request) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _edit() async {
    if (_loading || !_sameUser || _data?.kantin?.isApproved != true) {
      return;
    }
    await Navigator.pushNamed(context, AppRoutes.kantinProfilEdit);
    if (mounted && _sameUser) {
      await _load();
    }
  }

  void _home() =>
      Navigator.pushNamedAndRemoveUntil(context, AppRoutes.home, (_) => false);

  @override
  Widget build(BuildContext context) {
    final data = _sameUser ? _data : null;
    final k = data?.kantin;
    return Scaffold(
      appBar: AppHeader(
        title: const Text('Profil Kantin'),
        actions: [NotificationBell(onReturn: _load)],
      ),
      drawer: const AppDrawer(),
      bottomNavigationBar: k == null
          ? null
          : const KantinBottomNav(currentIndex: 3),
      body: AppBackground(
        variant: AppBackgroundVariant.abstractOverlay,
        overlayOpacity: .10,
        child: SafeArea(
          child: data == null
              ? (_loading && _sameUser
                    ? const AppLoading()
                    : Center(
                        child: SingleChildScrollView(
                          child: AppErrorState(
                            message:
                                'Data kantin tidak tersedia. Periksa koneksi dan sesi.',
                            onRetry: _sameUser ? _load : null,
                          ),
                        ),
                      ))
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
                            if (_loading) const LinearProgressIndicator(),
                            if (k == null) ...[
                              const Text(
                                'Tidak ada kantin aktif yang dapat dikelola.',
                              ),
                              const SizedBox(height: 16),
                              FilledButton(
                                onPressed: _home,
                                child: const Text('Kembali ke Beranda'),
                              ),
                            ] else ...[
                              AppDecoratedCard(
                                showBorder: true,
                                padding: EdgeInsets.zero,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    AspectRatio(
                                      aspectRatio: 16 / 9,
                                      child: AppNetworkImage(
                                        path: k.imageUrl,
                                        type: AppImageType.kantin,
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.all(20),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            k.nama,
                                            style: AppTypography.pageTitle,
                                          ),
                                          const SizedBox(height: 8),
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 8,
                                            children: [
                                              _tag(
                                                k.status.label,
                                                k.isApproved
                                                    ? AppTheme.success
                                                    : AppTheme.error,
                                              ),
                                              _tag(
                                                k.operationalLabel,
                                                k.isOperationallyOpen
                                                    ? AppTheme.success
                                                    : AppTheme.primary,
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 12),
                                          Text(
                                            k.deskripsi.isEmpty
                                                ? 'Belum ada deskripsi.'
                                                : k.deskripsi,
                                          ),
                                          const Divider(height: 28),
                                          _info(
                                            Icons.location_on_outlined,
                                            'Lokasi kantin',
                                            k.lokasi,
                                          ),
                                          const SizedBox(height: 16),
                                          _info(
                                            Icons.schedule,
                                            'Jam operasional',
                                            '${k.jamOperasional} WIB',
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              if (k.status ==
                                  KantinRegistrationStatus.suspended) ...[
                                AppDecoratedCard(
                                  variant: AppCardVariant.peach,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Kantin dinonaktifkan sementara',
                                        style: AppTypography.cardTitle,
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        k.alasanSuspend ??
                                            'Hubungi admin untuk informasi lebih lanjut.',
                                      ),
                                      const SizedBox(height: 8),
                                      const Text(
                                        'Informasi kantin tidak dapat diedit saat nonaktif.',
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),
                              ],
                              AppDecoratedCard(
                                showBorder: true,
                                onTap: () async {
                                  await Navigator.pushNamed(
                                    context,
                                    AppRoutes.profil,
                                  );
                                  if (mounted) {
                                    await _load();
                                  }
                                },
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Informasi Pemilik',
                                      style: AppTypography.sectionTitle,
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        ClipOval(
                                          child: AppNetworkImage(
                                            path: data.profile.imageUrl,
                                            type: AppImageType.profile,
                                            width: 56,
                                            height: 56,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                data.profile.displayName,
                                                style: AppTypography.cardTitle,
                                              ),
                                              if (data.profile.username != null)
                                                Text(
                                                  '@${data.profile.username}',
                                                ),
                                              const Text('Pemilik kantin'),
                                            ],
                                          ),
                                        ),
                                        const Icon(
                                          Icons.chevron_right,
                                          color: AppTheme.primary,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 20),
                              FilledButton.icon(
                                onPressed: k.isApproved && !_loading
                                    ? _edit
                                    : null,
                                icon: const Icon(Icons.edit_outlined),
                                label: const Text('Edit Profil Kantin'),
                              ),
                              const SizedBox(height: 8),
                              OutlinedButton(
                                onPressed: () async {
                                  await Navigator.pushNamed(
                                    context,
                                    AppRoutes.kantinMenunggu,
                                    arguments: k.id,
                                  );
                                  if (mounted) {
                                    await _load();
                                  }
                                },
                                child: const Text('Lihat Status Kantin'),
                              ),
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

  Widget _tag(String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .10),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(text, style: AppTypography.caption.copyWith(color: color)),
  );
  Widget _info(IconData icon, String label, String value) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, color: AppTheme.primary),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: AppTypography.caption),
            Text(value, style: AppTypography.body),
          ],
        ),
      ),
    ],
  );
}
