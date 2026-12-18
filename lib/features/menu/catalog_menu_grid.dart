import 'package:flutter/material.dart';

import '../../core/app_typography.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/models/catalog_menu.dart';
import '../../core/models/image_config.dart';
import '../../core/models/menu_model.dart';
import '../../core/theme.dart';
import '../../shared/app_empty_state.dart';
import '../../shared/app_network_image.dart';

class CatalogMenuGrid extends StatefulWidget {
  const CatalogMenuGrid({
    super.key,
    required this.menus,
    required this.onTap,
    this.query = '',
    this.showSearch = false,
    this.showKantin = true,
  });

  final List<CatalogMenu> menus;
  final ValueChanged<String> onTap;
  final String query;
  final bool showSearch;
  final bool showKantin;

  @override
  State<CatalogMenuGrid> createState() => _CatalogMenuGridState();
}

class _CatalogMenuGridState extends State<CatalogMenuGrid> {
  final _search = TextEditingController();
  MenuCategory? _category;
  CatalogSort _sort = CatalogSort.recommended;
  int _visible = 12;

  @override
  void didUpdateWidget(covariant CatalogMenuGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query) {
      _visible = 12;
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final result = CatalogMenu.filter(
      widget.menus,
      query: widget.showSearch ? _search.text : widget.query,
      category: _category,
      sort: _sort,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showSearch) ...[
          TextField(
            controller: _search,
            onChanged: (_) => setState(() => _visible = 12),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search_rounded),
              hintText: 'Cari menu kantin...',
              filled: true,
              fillColor: Colors.white,
            ),
          ),
          const SizedBox(height: 12),
        ],
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            _chip(null, 'Semua'),
            for (final c in MenuCategory.values) _chip(c, c.label),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Text(
                '${result.length} menu',
                style: AppTypography.description,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: PopupMenuButton<CatalogSort>(
                  tooltip: 'Urutkan menu',
                  color: Colors.white,
                  initialValue: _sort,
                  onSelected: (sort) {
                    setState(() {
                      _sort = sort;
                      _visible = 12;
                    });
                  },
                  itemBuilder: (_) => [
                    for (final sort in CatalogSort.values)
                      PopupMenuItem(value: sort, child: Text(sort.label)),
                  ],
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.82),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppTheme.primary.withValues(alpha: 0.65),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            _sort.label,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.caption.copyWith(
                              color: AppTheme.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.sort_rounded,
                          color: AppTheme.primary,
                          size: 20,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (result.isEmpty)
          AppEmptyState(
            icon: Icons.restaurant_menu_rounded,
            title: widget.menus.isEmpty
                ? 'Belum Ada Menu'
                : 'Menu Tidak Ditemukan',
            description: widget.menus.isEmpty
                ? 'Menu kantin akan tampil setelah penjual menambahkannya.'
                : 'Coba kata kunci atau kategori lain.',
          )
        else ...[
          for (final item in result.take(_visible)) ...[
            CatalogMenuCard(
              key: ValueKey(item.menu.id),
              item: item,
              showKantin: widget.showKantin,
              onTap: () => widget.onTap(item.menu.id),
            ),
            const SizedBox(height: 12),
          ],
        ],
        if (_visible < result.length) ...[
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: () => setState(() => _visible += 12),
            child: const Text('Lihat Menu Lainnya'),
          ),
        ],
      ],
    );
  }

  Widget _chip(MenuCategory? value, String label) => ChoiceChip(
    label: Text(label),
    selected: _category == value,
    selectedColor: AppTheme.tint,
    backgroundColor: Colors.white,
    showCheckmark: false,
    labelStyle: TextStyle(
      color: _category == value ? AppTheme.primary : AppTheme.textSecondary,
    ),
    onSelected: (_) => setState(() {
      _category = value;
      _visible = 12;
    }),
  );
}

class CatalogMenuCard extends StatelessWidget {
  const CatalogMenuCard({
    super.key,
    required this.item,
    required this.onTap,
    required this.showKantin,
  });

  final CatalogMenu item;
  final VoidCallback onTap;
  final bool showKantin;

  @override
  Widget build(BuildContext context) {
    final m = item.menu;
    final color = item.canOrder ? AppTheme.success : AppTheme.error;
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        side: const BorderSide(color: AppTheme.divider),
      ),
      child: InkWell(
        onTap: onTap,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final imageWidth = constraints.maxWidth < 300
                ? 92.0
                : constraints.maxWidth < 480
                ? 116.0
                : 144.0;
            return Stack(
              children: [
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: imageWidth,
                  child: AppNetworkImage(
                    path: m.imageUrl,
                    type: AppImageType.menu,
                    fit: BoxFit.cover,
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(imageWidth, 0, 0, 0),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 126),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            m.nama,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.cardTitle.copyWith(
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            showKantin
                                ? '${item.kantin.nama} • ${m.kategori.label}'
                                : m.kategori.label,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.caption.copyWith(
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          if (m.deskripsi.trim().isNotEmpty) ...[
                            const SizedBox(height: 5),
                            Text(
                              m.deskripsi,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.description.copyWith(
                                fontSize: 11,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Text(
                            MenuModel.rupiah(m.harga),
                            style: AppTypography.price.copyWith(
                              color: AppTheme.accent,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: item.canOrder
                                    ? AppTheme.sage
                                    : AppTheme.softBlush,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Text(
                                item.availabilityLabel,
                                style: AppTypography.caption.copyWith(
                                  color: color,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
