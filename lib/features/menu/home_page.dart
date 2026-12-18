import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/app_gradients.dart';
import '../../core/app_typography.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/models/kantin_model.dart';
import '../../core/models/catalog_menu.dart';
import '../../core/models/image_config.dart';
import '../../core/models/user_profile.dart';
import '../../core/notifiers/profile_notifier.dart';
import '../../core/route_names.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/profile_service.dart';
import '../../core/theme.dart';
import '../../shared/app_background.dart';
import '../../shared/app_bottom_nav.dart';
import '../../shared/app_decorated_card.dart';
import '../../shared/cart_snapshot_builder.dart';
import '../../shared/home_activity_card.dart';
import '../../shared/app_drawer.dart';
import '../../shared/app_empty_state.dart';
import '../../shared/app_header.dart';
import '../../shared/app_network_image.dart';
import '../../shared/app_section_header.dart';
import '../../shared/notification_bell.dart';
import '../../shared/app_error_state.dart';
import '../../shared/app_loading.dart';
import '../../core/services/kantin_service.dart';
import '../../core/services/menu_catalog_service.dart';
import 'catalog_menu_grid.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  final TextEditingController _searchController = TextEditingController();
  UserProfile? _profile;
  bool _isLoadingProfile = true;
  String? _profileError;
  int _profileRequestId = 0;
  List<KantinModel> _kantins = [];
  List<CatalogMenu> _menus = [];
  String? _menuError;
  String? _catalogOwner;
  String? _catalogError;
  bool _catalogLoading = true;
  int _catalogRequest = 0;
  Timer? _timer;
  StreamSubscription<dynamic>? _auth;

  Future<void> _loadKantins() async {
    if (!mounted) {
      return;
    }
    final owner = AuthService.currentUser?.id;
    final request = ++_catalogRequest;
    setState(() {
      _catalogLoading = true;
      _catalogError = null;
      _menuError = null;
      if (_catalogOwner != owner) {
        _kantins = [];
        _menus = [];
      }
      _catalogOwner = owner;
    });
    try {
      final rows = await KantinService.getApprovedKantins();
      if (!mounted ||
          request != _catalogRequest ||
          AuthService.currentUser?.id != owner) {
        return;
      }
      final approvedIds = rows.map((k) => k.id).toSet();
      setState(() {
        _kantins = rows;
        _menus = _menus
            .where((m) => approvedIds.contains(m.kantin.id))
            .toList();
      });
      try {
        final menus = await MenuCatalogService.getMenus(rows);
        if (!mounted ||
            request != _catalogRequest ||
            AuthService.currentUser?.id != owner) {
          return;
        }
        setState(() => _menus = menus);
      } catch (_) {
        if (mounted &&
            request == _catalogRequest &&
            AuthService.currentUser?.id == owner) {
          setState(() {
            _menus = [];
            _menuError = 'Gagal memuat menu. Periksa koneksi internet.';
          });
        }
      }
    } catch (_) {
      if (mounted && request == _catalogRequest) {
        setState(() {
          _kantins = [];
          _menus = [];
          _catalogError = 'Gagal memuat kantin. Periksa koneksi internet.';
        });
      }
    } finally {
      if (mounted && request == _catalogRequest) {
        setState(() => _catalogLoading = false);
      }
    }
  }

  Future<void> _refreshAll() async {
    await Future.wait([_loadProfile(), _loadKantins()]);
  }

  Future<void> _openCatalog([String? id]) async {
    await Navigator.pushNamed(context, AppRoutes.kantinMenuList, arguments: id);
    if (mounted) {
      await _loadKantins();
    }
  }

  Future<void> _openMenu(String menuId) async {
    await Navigator.pushNamed(context, AppRoutes.menuDetail, arguments: menuId);
    if (mounted) {
      await _loadKantins();
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ProfileNotifier.revision.addListener(_onProfileChanged);
    _refreshAll();
    _auth = AuthService.authStateChanges.listen((_) {
      if (mounted && AuthService.currentUser?.id != _catalogOwner) {
        _refreshAll();
      }
    }, onError: (Object _) {});
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      final state = WidgetsBinding.instance.lifecycleState;
      if (mounted &&
          !_catalogLoading &&
          ModalRoute.of(context)?.isCurrent == true &&
          (state == null || state == AppLifecycleState.resumed)) {
        _loadKantins();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _refreshAll();
    }
  }

  void _onProfileChanged() {
    if (mounted) {
      _loadProfile();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ProfileNotifier.revision.removeListener(_onProfileChanged);
    _timer?.cancel();
    _auth?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    final requestId = ++_profileRequestId;
    final userId = AuthService.currentUser?.id;
    setState(() {
      _isLoadingProfile = true;
      _profileError = null;
      if (_profile?.id != userId) {
        _profile = null;
      }
    });
    try {
      final profile = await ProfileService.getMyProfile();
      if (!mounted || requestId != _profileRequestId) {
        return;
      }
      if (userId == null ||
          AuthService.currentUser?.id != userId ||
          profile.id != userId) {
        throw StateError('Session pengguna telah berubah.');
      }
      final roleChanged = _profile != null && _profile!.role != profile.role;
      setState(() => _profile = profile);
      if (roleChanged) {
        ProfileNotifier.notifyChanged();
      }
    } catch (_) {
      if (!mounted || requestId != _profileRequestId) {
        return;
      }
      setState(() {
        if (AuthService.currentUser?.id != userId) {
          _profile = null;
        }
        _profileError = 'Profil gagal dimuat.';
      });
    } finally {
      if (mounted && requestId == _profileRequestId) {
        setState(() => _isLoadingProfile = false);
      }
    }
  }

  Widget _buildGreeting() {
    final profile = _profile?.id == AuthService.currentUser?.id
        ? _profile
        : null;
    final name = profile?.displayName;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Selamat datang kembali!',
                style: AppTypography.caption.copyWith(
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                name == null ? 'Halo! 👋' : 'Halo, $name! 👋',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.pageTitle.copyWith(
                  color: AppTheme.textPrimary,
                  fontSize: 22,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Mau makan apa hari ini?',
                style: AppTypography.description.copyWith(
                  color: AppTheme.textSecondary,
                ),
              ),
              if (_profileError != null)
                TextButton.icon(
                  onPressed: _isLoadingProfile ? null : _loadProfile,
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Muat ulang profil'),
                ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Material(
          color: Colors.white,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () async {
              await Navigator.pushNamed(context, AppRoutes.profil);
              if (mounted) {
                await _loadProfile();
              }
            },
            child: Padding(
              padding: const EdgeInsets.all(3),
              child: ClipOval(
                child: AppNetworkImage(
                  path: profile?.imageUrl,
                  type: AppImageType.profile,
                  width: 52,
                  height: 52,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildWelcomeBanner() {
    return AppDecoratedCard(
      variant: AppCardVariant.maroon,
      radius: AppSpacing.heroRadius,
      showAbstract: true,
      showShadow: true,
      overlayColor: Colors.white,
      overlayOpacity: 0.30,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Sudah makan belum?',
            style: AppTypography.handwritten.copyWith(
              color: const Color(0xFFFFD8CD),
              fontSize: 19,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Makan enak,\nkuliah semangat!',
            style: AppTypography.hero.copyWith(
              color: Colors.white,
              fontSize: 26,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Icon(
                Icons.location_on_outlined,
                color: Colors.white70,
                size: 18,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Jelajahi kantin belakang kampus UNSIKA.',
                  style: AppTypography.description.copyWith(
                    color: Colors.white70,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Icon(
                Icons.ramen_dining_rounded,
                size: 40,
                color: Colors.white.withValues(alpha: 0.65),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCartReminder() {
    return CartSnapshotBuilder(
      builder: (context, cart) {
        if (cart == null || cart.entries.isEmpty) {
          return const SizedBox.shrink();
        }
        return HomeActivityCard(
          icon: Icons.shopping_cart_outlined,
          title: 'Masih ada menu di keranjang',
          subtitle: '${cart.itemCount} pcs • ${cart.kantinIds.length} kantin',
          onTap: () {
            Navigator.pushNamed(context, AppRoutes.keranjang);
          },
        );
      },
    );
  }

  Widget _buildSearchBar() {
    return TextField(
      controller: _searchController,
      onChanged: (_) => setState(() {}),
      style: AppTypography.body,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Cari menu atau kantin...',
        hintStyle: AppTypography.description.copyWith(
          color: AppTheme.textSecondary,
        ),
        prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.primary),
        suffixIcon: _searchController.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Hapus pencarian',
                onPressed: () {
                  _searchController.clear();
                  setState(() {});
                },
                icon: const Icon(Icons.close_rounded),
              ),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.inputRadius),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.inputRadius),
          borderSide: const BorderSide(color: AppTheme.divider),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.inputRadius),
          borderSide: const BorderSide(color: AppTheme.primary, width: 1.5),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.toLowerCase().trim();
    final keyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;
    final filteredKantin =
        (_catalogOwner == AuthService.currentUser?.id
                ? _kantins
                : <KantinModel>[])
            .where((kantin) {
              return '${kantin.nama} ${kantin.lokasi} ${kantin.deskripsi}'
                  .toLowerCase()
                  .contains(query);
            })
            .toList()
          ..sort((a, b) {
            final status = (b.isOperationallyOpen ? 1 : 0).compareTo(
              a.isOperationallyOpen ? 1 : 0,
            );
            if (status != 0) {
              return status;
            }
            final name = a.nama.toLowerCase().compareTo(b.nama.toLowerCase());
            return name == 0 ? a.id.compareTo(b.id) : name;
          });

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppHeader(
        actions: [NotificationBell(onReturn: _refreshAll)],
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Pojok Kantin',
              style: AppTypography.pageTitle.copyWith(
                color: Colors.white,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              '— UNSIKA —',
              style: AppTypography.caption.copyWith(
                color: Colors.white70,
                fontSize: 10,
                letterSpacing: 1.5,
              ),
            ),
          ],
        ),
      ),
      drawer: const AppDrawer(),
      bottomNavigationBar: const AppBottomNav(currentIndex: 0),
      // Konten tetap menyusut saat keyboard muncul, tetapi ukuran
      // background tidak bergantung pada tinggi body Scaffold.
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
                overlayColor: AppTheme.primary,
                overlayOpacity: 0.10,
                child: SizedBox.shrink(),
              ),
            ),
          ),
          Column(
            children: [
              Expanded(
                child: SafeArea(
                  child: RefreshIndicator(
                    onRefresh: _refreshAll,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(AppSpacing.pagePadding),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 960),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildGreeting(),
                              const SizedBox(height: 20),
                              _buildSearchBar(),
                              const SizedBox(height: 20),
                              _buildWelcomeBanner(),
                              const SizedBox(height: AppSpacing.sectionGap),
                              Row(
                                children: [
                                  const Expanded(
                                    child: Text(
                                      'Kantin Kampus',
                                      style: AppTypography.sectionTitle,
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () => _openCatalog(),
                                    child: const Text('Lihat Semua'),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Jelajahi kantin terdaftar di sekitar kampus.',
                              ),
                              const SizedBox(height: 12),
                              if (_catalogLoading &&
                                  filteredKantin.isEmpty &&
                                  _catalogError == null)
                                const Padding(
                                  padding: EdgeInsets.all(20),
                                  child: AppLoading(
                                    message: 'Memuat kantin...',
                                  ),
                                )
                              else if (_catalogError != null)
                                AppErrorState(
                                  message: _catalogError!,
                                  onRetry: _loadKantins,
                                )
                              else if (filteredKantin.isEmpty)
                                AppEmptyState(
                                  icon: Icons.storefront_outlined,
                                  title: query.isEmpty
                                      ? 'Belum Ada Kantin'
                                      : 'Kantin Tidak Ditemukan',
                                  description: query.isEmpty
                                      ? 'Kantin yang terdaftar akan tampil di sini.'
                                      : 'Coba gunakan kata kunci lain.',
                                )
                              else
                                SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      for (
                                        var index = 0;
                                        index < filteredKantin.length;
                                        index++
                                      ) ...[
                                        if (index > 0)
                                          const SizedBox(width: 12),
                                        _HomeKantinCard(
                                          kantin: filteredKantin[index],
                                          onTap: () => _openCatalog(
                                            filteredKantin[index].id,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              const SizedBox(height: AppSpacing.sectionGap),
                              const AppSectionHeader(
                                title: 'Pilihan Menu',
                                subtitle:
                                    'Temukan makanan dan minuman favoritmu.',
                              ),
                              const SizedBox(height: 12),
                              if (_catalogLoading && _menus.isEmpty)
                                const AppLoading(message: 'Memuat menu...')
                              else if (_catalogError != null ||
                                  _menuError != null)
                                AppErrorState(
                                  message:
                                      _menuError ??
                                      'Gagal memuat katalog menu.',
                                  onRetry: _loadKantins,
                                )
                              else
                                CatalogMenuGrid(
                                  key: ValueKey(_catalogOwner),
                                  menus:
                                      _catalogOwner ==
                                          AuthService.currentUser?.id
                                      ? _menus
                                      : const <CatalogMenu>[],
                                  query: query,
                                  onTap: _openMenu,
                                ),
                              const SizedBox(height: 20),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // Keep the activity outside the scrollable catalogue, so the
              // banner and last menu card never overlap.
              if (!keyboardVisible) _buildCartReminder(),
            ],
          ),
        ],
      ),
    );
  }
}

// Kartu kantin khusus Beranda.
class _HomeKantinCard extends StatelessWidget {
  final KantinModel kantin;
  final VoidCallback onTap;

  const _HomeKantinCard({required this.kantin, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isOpen = kantin.isOperationallyOpen;
    final statusColor = isOpen ? AppTheme.success : AppTheme.error;

    return SizedBox(
      width: 200,
      child: Card(
        margin: EdgeInsets.zero,
        elevation: 0,
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          side: const BorderSide(color: AppTheme.divider),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AppNetworkImage(
                      path: kantin.imageUrl,
                      type: AppImageType.kantin,
                    ),
                    Positioned(
                      top: 8,
                      right: 8,
                      left: 8,
                      child: Align(
                        alignment: Alignment.topRight,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.circle, size: 7, color: statusColor),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  isOpen ? 'Buka' : 'Tutup',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.caption.copyWith(
                                    color: statusColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      kantin.nama,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.cardTitle.copyWith(
                        color: AppTheme.primary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _detailRow(Icons.location_on_outlined, kantin.lokasi),
                    const SizedBox(height: 4),
                    _detailRow(
                      Icons.access_time_outlined,
                      '${kantin.jamOperasional} WIB',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailRow(IconData icon, String value) => Row(
    children: [
      Icon(icon, size: 15, color: AppTheme.textSecondary),
      const SizedBox(width: 6),
      Expanded(
        child: Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.caption.copyWith(color: AppTheme.textSecondary),
        ),
      ),
    ],
  );
}
