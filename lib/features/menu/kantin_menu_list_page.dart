import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/app_typography.dart';
import '../../core/models/catalog_menu.dart';
import '../../core/models/image_config.dart';
import '../../core/models/kantin_model.dart';
import '../../core/route_names.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/kantin_service.dart';
import '../../core/services/menu_catalog_service.dart';
import '../../core/theme.dart';
import '../../shared/app_empty_state.dart';
import '../../shared/app_error_state.dart';
import '../../shared/app_header.dart';
import '../../shared/app_loading.dart';
import '../../shared/app_network_image.dart';
import 'catalog_background.dart';
import 'catalog_menu_grid.dart';

class KantinMenuListPage extends StatefulWidget {
  const KantinMenuListPage({super.key, this.kantinId});
  final String? kantinId;

  @override
  State<KantinMenuListPage> createState() => _KantinMenuListPageState();
}

class _KantinMenuListPageState extends State<KantinMenuListPage>
    with WidgetsBindingObserver {
  final _owner = AuthService.currentUser?.id;
  final _search = TextEditingController();
  List<KantinModel> _rows = [];
  List<CatalogMenu> _menus = [];
  String? _selectedId, _error, _menuError;
  bool _loading = true;
  int _request = 0;
  Timer? _timer;
  StreamSubscription<dynamic>? _auth;

  bool get _same => _owner != null && AuthService.currentUser?.id == _owner;

  @override
  void initState() {
    super.initState();
    _selectedId = widget.kantinId;
    WidgetsBinding.instance.addObserver(this);
    _auth = AuthService.authStateChanges.listen((_) {
      if (mounted && !_same) {
        _request++;
        setState(() {
          _rows = [];
          _menus = [];
          _loading = false;
        });
      }
    }, onError: (Object _) {});
    unawaited(_load());
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      final state = WidgetsBinding.instance.lifecycleState;
      if (mounted &&
          !_loading &&
          ModalRoute.of(context)?.isCurrent == true &&
          (state == null || state == AppLifecycleState.resumed)) {
        unawaited(_load(quiet: true));
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _auth?.cancel();
    _search.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        mounted &&
        ModalRoute.of(context)?.isCurrent == true) {
      unawaited(_load(quiet: true));
    }
  }

  Future<void> _load({bool quiet = false}) async {
    if (!mounted || !_same) {
      return;
    }
    final request = ++_request;
    final selected = _selectedId;
    if (!quiet) {
      setState(() {
        _loading = true;
        _error = null;
        _menuError = null;
      });
    }
    try {
      final rows = await KantinService.getApprovedKantins();
      // Stable carousel order: status changes must not shift the selected page.
      rows.sort((a, b) {
        final name = a.nama.toLowerCase().compareTo(b.nama.toLowerCase());
        return name == 0 ? a.id.compareTo(b.id) : name;
      });
      if (!mounted || !_same || request != _request) {
        return;
      }
      List<CatalogMenu> menus = [];
      String? menuError;
      if (selected != null) {
        try {
          // Load once for the carousel so each swipe can change menus immediately.
          menus = await MenuCatalogService.getMenus(rows);
        } catch (_) {
          menuError = 'Gagal memuat menu kantin.';
        }
      }
      if (!mounted || !_same || request != _request) {
        return;
      }
      setState(() {
        _rows = rows;
        _menus = menus;
        _error = null;
        _menuError = menuError;
      });
    } catch (_) {
      if (mounted && _same && request == _request) {
        setState(() {
          _rows = [];
          _menus = [];
          _error = 'Gagal memuat daftar kantin.';
        });
      }
    } finally {
      if (mounted && request == _request) {
        setState(() => _loading = false);
      }
    }
  }

  // Open a separate route instead of replacing the current selection.
  // Back then restores the actual previous screen and its selected carousel page.
  Future<void> _openKantinCatalog([String? id]) async {
    await Navigator.pushNamed(context, AppRoutes.kantinMenuList, arguments: id);
    if (mounted && _same) {
      await _load(quiet: true);
    }
  }

  Future<void> _openMenu(String id) async {
    await Navigator.pushNamed(context, AppRoutes.menuDetail, arguments: id);
    if (mounted && _same) {
      await _load(quiet: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final matches = _rows.where((k) => k.id == _selectedId);
    final selected = matches.isEmpty ? null : matches.first;
    final query = _search.text.toLowerCase().trim();
    final rows = _rows
        .where(
          (k) => '${k.nama} ${k.lokasi} ${k.deskripsi}'.toLowerCase().contains(
            query,
          ),
        )
        .toList();
    return Scaffold(
      appBar: AppHeader(
        title: Text(_selectedId == null ? 'Daftar Kantin' : 'Detail Kantin'),
        actions: [
          IconButton(
            onPressed: _loading ? null : () => _load(),
            icon: const Icon(Icons.refresh),
            tooltip: 'Muat ulang',
          ),
        ],
      ),
      body: CatalogBackground(
        child: !_same
            ? const Center(child: Text('Sesi berubah.'))
            : _loading
            ? const AppLoading()
            : _error != null
            ? AppErrorState(message: _error!, onRetry: () => _load())
            : RefreshIndicator(
                onRefresh: () => _load(quiet: true),
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(20),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 860),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_selectedId != null) ...[
                            OutlinedButton.icon(
                              onPressed: () => _openKantinCatalog(),
                              icon: const Icon(Icons.storefront_outlined),
                              label: const Text('Lihat Semua Kantin'),
                            ),
                            const SizedBox(height: 16),
                            if (selected == null)
                              const AppEmptyState(
                                icon: Icons.storefront_outlined,
                                title: 'Kantin Tidak Tersedia',
                                description:
                                    'Kantin ini tidak lagi tercantum dalam daftar kantin terdaftar.',
                              )
                            else ...[
                              _KantinCarousel(
                                key: ValueKey(_rows.map((k) => k.id).join(',')),
                                kantins: _rows,
                                selectedId: selected.id,
                                owner: _owner,
                                onChanged: (id) {
                                  if (_selectedId != id) {
                                    setState(() => _selectedId = id);
                                  }
                                },
                              ),
                              const SizedBox(height: 24),
                              const Text(
                                'Menu Kantin',
                                style: AppTypography.sectionTitle,
                              ),
                              const SizedBox(height: 6),
                              if (!selected.isOperationallyOpen) ...[
                                const Text(
                                  'Kantin sedang tutup. Kamu masih bisa melihat menu.',
                                  style: AppTypography.description,
                                ),
                                const SizedBox(height: 12),
                              ],
                              if (_menuError != null)
                                AppErrorState(
                                  message: _menuError!,
                                  onRetry: () => _load(),
                                )
                              else
                                CatalogMenuGrid(
                                  key: ValueKey(selected.id),
                                  menus: _menus
                                      .where(
                                        (item) => item.kantin.id == selected.id,
                                      )
                                      .toList(),
                                  showKantin: false,
                                  showSearch: true,
                                  onTap: _openMenu,
                                ),
                            ],
                          ] else ...[
                            TextField(
                              controller: _search,
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                prefixIcon: Icon(Icons.search),
                                hintText: 'Cari nama atau lokasi kantin',
                                filled: true,
                                fillColor: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 16),
                            if (rows.isEmpty)
                              const AppEmptyState(
                                icon: Icons.storefront_outlined,
                                title: 'Kantin Tidak Ditemukan',
                                description: 'Belum ada kantin yang sesuai.',
                              ),
                            for (final k in rows) ...[
                              _KantinCard(
                                kantin: k,
                                isOwner: k.ownerId == _owner,
                                onTap: () => _openKantinCatalog(k.id),
                              ),
                              const SizedBox(height: 12),
                            ],
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _KantinCarousel extends StatefulWidget {
  const _KantinCarousel({
    super.key,
    required this.kantins,
    required this.selectedId,
    required this.owner,
    required this.onChanged,
  });

  final List<KantinModel> kantins;
  final String selectedId;
  final String? owner;
  final ValueChanged<String> onChanged;

  @override
  State<_KantinCarousel> createState() => _KantinCarouselState();
}

class _KantinCarouselState extends State<_KantinCarousel> {
  late final PageController _controller;
  int get _index => widget.kantins.indexWhere((k) => k.id == widget.selectedId);

  @override
  void initState() {
    super.initState();
    final index = _index;
    _controller = PageController(
      initialPage: index < 0 ? 0 : index,
      viewportFraction: 1.0,
      keepPage: false,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _move(int index) {
    if (!_controller.hasClients ||
        index < 0 ||
        index >= widget.kantins.length) {
      return;
    }
    unawaited(
      _controller.animateToPage(
        index,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        // Short landscape banner; the height no longer grows with unused
        // space in the card body.
        final imageHeight = (width / 2.65).clamp(100.0, 150.0).toDouble();
        final contentHeight = widget.kantins.fold<double>(0, (max, k) {
          final height = _KantinCard.detailContentHeight(context, k, width);
          return height > max ? height : max;
        });
        return Column(
          children: [
            SizedBox(
              height: imageHeight + contentHeight,
              child: PageView.builder(
                controller: _controller,
                itemCount: widget.kantins.length,
                onPageChanged: (index) =>
                    widget.onChanged(widget.kantins[index].id),
                itemBuilder: (context, index) {
                  final k = widget.kantins[index];
                  return Align(
                    alignment: Alignment.topCenter,
                    child: SizedBox(
                      width: width,
                      child: _KantinCard(
                        kantin: k,
                        detail: true,
                        isOwner: k.ownerId == widget.owner,
                        photoHeight: imageHeight,
                      ),
                    ),
                  );
                },
              ),
            ),
            if (widget.kantins.length > 1)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    tooltip: 'Kantin sebelumnya',
                    onPressed: _index <= 0 ? null : () => _move(_index - 1),
                    icon: const Icon(Icons.chevron_left_rounded),
                    color: AppTheme.primary,
                  ),
                  Text(
                    '${_index + 1} / ${widget.kantins.length}',
                    style: AppTypography.caption,
                  ),
                  IconButton(
                    tooltip: 'Kantin berikutnya',
                    onPressed: _index >= widget.kantins.length - 1
                        ? null
                        : () => _move(_index + 1),
                    icon: const Icon(Icons.chevron_right_rounded),
                    color: AppTheme.primary,
                  ),
                ],
              ),
          ],
        );
      },
    );
  }
}

class _KantinCard extends StatelessWidget {
  const _KantinCard({
    required this.kantin,
    this.detail = false,
    this.isOwner = false,
    this.photoHeight,
    this.onTap,
  });

  final KantinModel kantin;
  final bool detail, isOwner;
  final double? photoHeight;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isOpen = kantin.isOperationallyOpen;
    final photo = Stack(
      fit: StackFit.expand,
      children: [
        AppNetworkImage(
          path: kantin.imageUrl,
          type: AppImageType.kantin,
          fit: BoxFit.cover,
        ),
        Positioned(
          top: 8,
          left: 8,
          right: 8,
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: 6,
            runSpacing: 6,
            children: [
              if (isOwner)
                _photoBadge(
                  label: 'Kantin Milikmu',
                  foreground: AppTheme.primary,
                  background: AppTheme.tint,
                  icon: Icons.verified_outlined,
                ),
              _photoBadge(
                label: kantin.operationalLabel,
                foreground: isOpen ? AppTheme.success : AppTheme.error,
                background: Colors.white,
                icon: Icons.circle,
                iconSize: 7,
              ),
            ],
          ),
        ),
      ],
    );
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppTheme.divider),
      ),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (photoHeight != null)
              SizedBox(height: photoHeight, child: photo)
            else
              AspectRatio(aspectRatio: 16 / 9, child: photo),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    kantin.nama,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: _nameStyle,
                  ),
                  const SizedBox(height: 6),
                  _info(Icons.location_on_outlined, kantin.lokasi),
                  const SizedBox(height: 4),
                  _info(
                    Icons.access_time_outlined,
                    '${kantin.jamOperasional} WIB',
                  ),
                  if (detail && kantin.deskripsi.trim().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    // The full description stays accessible without expanding a
                    // page of the fixed-height swipe carousel.
                    InkWell(
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: Text(kantin.nama),
                          content: SingleChildScrollView(
                            child: Text(
                              kantin.deskripsi,
                              style: AppTypography.description,
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: const Text('Tutup'),
                            ),
                          ],
                        ),
                      ),
                      child: Text(
                        kantin.deskripsi,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: _descriptionStyle,
                      ),
                    ),
                  ],
                  if (!detail) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Lihat detail',
                      style: AppTypography.caption.copyWith(
                        color: AppTheme.primary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static final _nameStyle = AppTypography.sectionTitle.copyWith(fontSize: 16);
  static final _descriptionStyle = AppTypography.description.copyWith(
    color: AppTheme.textSecondary,
    fontSize: 12,
  );
  static final _infoStyle = AppTypography.description.copyWith(
    color: AppTheme.textSecondary,
    fontSize: 11,
  );

  // Measure the same compact text as the card, including user text scaling,
  // so PageView can fit its content without forcing a tall photo.
  static double detailContentHeight(
    BuildContext context,
    KantinModel kantin,
    double cardWidth,
  ) {
    final width = (cardWidth - 24).clamp(1.0, double.infinity).toDouble();
    double measure(String text, TextStyle style, double availableWidth) {
      final painter =
          TextPainter(
            text: TextSpan(
              text: text,
              style: DefaultTextStyle.of(context).style.merge(style),
            ),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
            maxLines: 2,
            ellipsis: '…',
          )..layout(
            maxWidth: availableWidth.clamp(1.0, double.infinity).toDouble(),
          );
      final height = painter.height;
      painter.dispose();
      return height;
    }

    double infoHeight(String text) {
      final measured = measure(text, _infoStyle, width - 21);
      return measured > 15 ? measured : 15;
    }

    var height =
        24.0 +
        measure(kantin.nama, _nameStyle, width) +
        6 +
        infoHeight(kantin.lokasi) +
        4 +
        infoHeight('${kantin.jamOperasional} WIB');
    if (kantin.deskripsi.trim().isNotEmpty) {
      height += 8 + measure(kantin.deskripsi, _descriptionStyle, width);
    }
    // Small safety allowance for rounding in text/layout.
    return height + 4;
  }

  Widget _photoBadge({
    required String label,
    required Color foreground,
    required Color background,
    required IconData icon,
    double iconSize = 13,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: iconSize, color: foreground),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.caption.copyWith(color: foreground),
            ),
          ),
        ],
      ),
    );
  }

  Widget _info(IconData icon, String value) => Row(
    children: [
      Icon(icon, size: 15, color: AppTheme.primary),
      const SizedBox(width: 6),
      Expanded(
        child: Text(
          value,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: _infoStyle,
        ),
      ),
    ],
  );
}
