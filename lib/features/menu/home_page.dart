import 'package:flutter/material.dart';

import '../../core/app_gradients.dart';
import '../../core/app_typography.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/dummy_data.dart';
import '../../core/models.dart';
import '../../core/models/image_config.dart';
import '../../core/models/user_profile.dart';
import '../../core/notifiers/profile_notifier.dart';
import '../../core/route_names.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/profile_service.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../shared/app_background.dart';
import '../../shared/app_bottom_nav.dart';
import '../../shared/app_decorated_card.dart';
import '../../shared/app_drawer.dart';
import '../../shared/app_empty_state.dart';
import '../../shared/app_header.dart';
import '../../shared/app_network_image.dart';
import '../../shared/app_section_header.dart';
import '../../shared/notification_bell.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final TextEditingController _searchController = TextEditingController();
  UserProfile? _profile;
  bool _isLoadingProfile = true;
  String? _profileError;
  int _profileRequestId = 0;
  String _selectedCategory = 'Semua';

  final List<String> _categories = const [
    'Semua',
    'Makanan',
    'Minuman',
    'Snack',
    'Kantin',
  ];

  @override
  void initState() {
    super.initState();
    ProfileNotifier.revision.addListener(_onProfileChanged);
    _loadProfile();
  }

  void _onProfileChanged() {
    if (mounted) _loadProfile();
  }

  @override
  void dispose() {
    ProfileNotifier.revision.removeListener(_onProfileChanged);
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    final requestId = ++_profileRequestId;
    final userId = AuthService.currentUser?.id;
    setState(() {
      _isLoadingProfile = true;
      _profileError = null;
      if (_profile?.id != userId) _profile = null;
    });
    try {
      final profile = await ProfileService.getMyProfile();
      if (!mounted || requestId != _profileRequestId) return;
      if (userId == null ||
          AuthService.currentUser?.id != userId ||
          profile.id != userId) {
        throw StateError('Session pengguna telah berubah.');
      }
      setState(() => _profile = profile);
    } catch (_) {
      if (!mounted || requestId != _profileRequestId) return;
      setState(() {
        if (AuthService.currentUser?.id != userId) _profile = null;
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
              if (mounted) await _loadProfile();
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

  IconData _categoryIcon(String category) {
    switch (category) {
      case 'Makanan':
        return Icons.restaurant_rounded;
      case 'Minuman':
        return Icons.local_drink_outlined;
      case 'Snack':
        return Icons.cookie_outlined;
      case 'Kantin':
        return Icons.storefront_outlined;
      default:
        return Icons.grid_view_rounded;
    }
  }

  Widget _buildCategories() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: _categories.map((category) {
          final selected = _selectedCategory == category;
          final foreground = selected ? Colors.white : AppTheme.primary;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              selected: selected,
              showCheckmark: false,
              label: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(_categoryIcon(category), size: 17, color: foreground),
                  const SizedBox(width: 6),
                  Text(category),
                ],
              ),
              labelStyle: AppTypography.caption.copyWith(
                color: foreground,
                fontWeight: FontWeight.w600,
              ),
              selectedColor: AppTheme.primary,
              backgroundColor: Colors.white,
              side: BorderSide(
                color: selected ? AppTheme.primary : AppTheme.divider,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30),
              ),
              onSelected: (_) => setState(() => _selectedCategory = category),
            ),
          );
        }).toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.toLowerCase().trim();
    final filteredMenu = DummyData.menu.where((menu) {
      final matchesCategory =
          _selectedCategory == 'Semua' ||
          _selectedCategory == 'Kantin' ||
          menu.kategori.toLowerCase() == _selectedCategory.toLowerCase();
      final kantin = DummyData.cariKantin(menu.kantinId);
      final matchesSearch =
          menu.nama.toLowerCase().contains(query) ||
          menu.deskripsi.toLowerCase().contains(query) ||
          (kantin?.nama.toLowerCase().contains(query) ?? false);
      return matchesCategory && matchesSearch;
    }).toList();
    final filteredKantin = DummyData.kantin.where((kantin) {
      return kantin.nama.toLowerCase().contains(query) ||
          kantin.lokasi.toLowerCase().contains(query);
    }).toList();

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppHeader(
        actions: const [
          NotificationBell(),
        ],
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
          SafeArea(
            child: RefreshIndicator(
              onRefresh: _loadProfile,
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
                        const AppSectionHeader(
                          title: 'Jelajahi Menu',
                          subtitle: 'Pilih sesuai selera makanmu.',
                        ),
                        const SizedBox(height: 12),
                        _buildCategories(),
                        const SizedBox(height: AppSpacing.sectionGap),
                        if (_selectedCategory == 'Semua' ||
                            _selectedCategory == 'Kantin') ...[
                          Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'Kantin Kampus',
                                  style: AppTypography.sectionTitle,
                                ),
                              ),
                              TextButton(
                                onPressed: () => Navigator.pushNamed(
                                  context,
                                  AppRoutes.kantinMenuList,
                                ),
                                child: const Text('Lihat Semua'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (filteredKantin.isEmpty)
                            const AppEmptyState(
                              icon: Icons.storefront_outlined,
                              title: 'Kantin Tidak Ditemukan',
                              description: 'Coba gunakan kata kunci lain.',
                            )
                          else
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  for (
                                    var index = 0;
                                    index < filteredKantin.length;
                                    index++
                                  ) ...[
                                    if (index > 0) const SizedBox(width: 12),
                                    _HomeKantinCard(
                                      kantin: filteredKantin[index],
                                      onTap: () => Navigator.pushNamed(
                                        context,
                                        AppRoutes.kantinMenuList,
                                        arguments: filteredKantin[index].id,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          const SizedBox(height: AppSpacing.sectionGap),
                        ],
                        if (_selectedCategory != 'Kantin') ...[
                          const AppSectionHeader(
                            title: 'Pilihan Menu',
                            subtitle: 'Temukan makanan dan minuman favoritmu.',
                          ),
                          const SizedBox(height: 14),
                          if (filteredMenu.isEmpty)
                            const AppEmptyState(
                              icon: Icons.restaurant_outlined,
                              title: 'Menu Tidak Ditemukan',
                              description:
                                  'Coba kategori atau kata kunci lainnya.',
                            )
                          else
                            ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: filteredMenu.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 12),
                              itemBuilder: (context, index) {
                                final menu = filteredMenu[index];
                                void openMenu() {
                                  Navigator.pushNamed(
                                    context,
                                    AppRoutes.menuDetail,
                                    arguments: menu,
                                  );
                                }

                                return _HomeMenuCard(
                                  menu: menu,
                                  onTap: openMenu,
                                  onAdd: openMenu,
                                );
                              },
                            ),
                        ],
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Kartu kantin khusus Beranda.
class _HomeKantinCard extends StatelessWidget {
  final Kantin kantin;
  final VoidCallback onTap;

  const _HomeKantinCard({required this.kantin, required this.onTap});

  @override
  Widget build(BuildContext context) {
    // Status demo sementara, diganti data Supabase pada Fase 6.
    final isOpen = kantin.id != 'K003';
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
                    if (kantin.imagePath.isNotEmpty)
                      Image.asset(
                        kantin.imagePath,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) =>
                            _placeholder(),
                      )
                    else
                      _placeholder(),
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
                      '${kantin.jamBuka} - ${kantin.jamTutup}',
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

  Widget _placeholder() => Container(
    color: AppTheme.softBlush,
    alignment: Alignment.center,
    child: const Icon(
      Icons.storefront_outlined,
      size: 42,
      color: AppTheme.primary,
    ),
  );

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

// Kartu menu khusus Beranda.
class _HomeMenuCard extends StatelessWidget {
  final MenuKantin menu;
  final VoidCallback onTap;
  final VoidCallback onAdd;

  const _HomeMenuCard({
    required this.menu,
    required this.onTap,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final kantin = DummyData.cariKantin(menu.kantinId);

    return AppDecoratedCard(
      variant: AppCardVariant.white,
      radius: AppSpacing.cardRadius,
      showBorder: true,
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final imageSize = constraints.maxWidth < 280 ? 80.0 : 100.0;
          final image = ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: imageSize,
              height: imageSize,
              child: menu.imagePath.isNotEmpty
                  ? Image.asset(
                      menu.imagePath,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) =>
                          _placeholder(),
                    )
                  : _placeholder(),
            ),
          );
          final details = Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                menu.nama,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.cardTitle.copyWith(
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                kantin?.nama ?? 'Kantin Kampus',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.caption.copyWith(
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                menu.deskripsi,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.description.copyWith(
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                runSpacing: 2,
                children: [
                  Text(
                    formatRupiah(menu.harga),
                    style: AppTypography.price.copyWith(
                      color: AppTheme.primary,
                      fontSize: 15,
                    ),
                  ),
                  if (menu.tersedia)
                    IconButton(
                      tooltip: 'Lihat menu',
                      onPressed: onAdd,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(
                        width: 48,
                        height: 48,
                      ),
                      icon: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: AppTheme.primary,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.add_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    )
                  else
                    Text(
                      'Habis',
                      style: AppTypography.caption.copyWith(
                        color: AppTheme.error,
                      ),
                    ),
                ],
              ),
            ],
          );
          // Fallback vertikal jika ruang terlalu sempit.
          if (constraints.maxWidth < 210) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: image),
                const SizedBox(height: 8),
                details,
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              image,
              const SizedBox(width: 12),
              Expanded(child: details),
            ],
          );
        },
      ),
    );
  }

  Widget _placeholder() => Container(
    color: AppTheme.softBlush,
    alignment: Alignment.center,
    child: Icon(
      menu.kategori.toLowerCase() == 'minuman'
          ? Icons.local_drink_outlined
          : Icons.restaurant_rounded,
      color: AppTheme.primary,
      size: 36,
    ),
  );
}
