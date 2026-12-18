import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/app_typography.dart';
import '../../core/models/image_config.dart';
import '../../core/models/kantin_model.dart';
import '../../core/models/menu_model.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/image_service.dart';
import '../../core/services/menu_service.dart';
import '../../core/theme.dart';
import '../../shared/app_decorated_card.dart';
import '../../shared/app_error_state.dart';
import '../../shared/app_header.dart';
import '../../shared/app_loading.dart';
import '../../shared/app_network_image.dart';
import '../../shared/image_picker_sheet.dart';
import 'seller_menu_background.dart';

class MenuFormPage extends StatefulWidget {
  const MenuFormPage({super.key, this.menuId});
  final String? menuId;

  @override
  State<MenuFormPage> createState() => _MenuFormPageState();
}

class _MenuFormPageState extends State<MenuFormPage> {
  final _owner = AuthService.currentUser?.id;
  final _form = GlobalKey<FormState>();
  final _nama = TextEditingController();
  final _harga = TextEditingController();
  final _deskripsi = TextEditingController();
  MenuCategory _category = MenuCategory.makanan;
  KantinModel? _kantin;
  MenuModel? _menu;
  ProcessedImage? _image;
  StreamSubscription<dynamic>? _auth;
  bool _remove = false, _busy = false, _loading = true, _available = true;
  bool _uncertain = false;
  String? _error;

  bool get _editing => widget.menuId != null;
  bool get _sameUser => _owner != null && AuthService.currentUser?.id == _owner;
  bool get _enabled =>
      !_busy &&
      !_loading &&
      !_uncertain &&
      _sameUser &&
      _kantin?.isApproved == true &&
      (!_editing || _menu != null);

  @override
  void initState() {
    super.initState();
    _auth = AuthService.authStateChanges.listen((_) {
      if (mounted && !_sameUser) {
        _nama.clear();
        _harga.clear();
        _deskripsi.clear();
        setState(() {
          _kantin = null;
          _menu = null;
          _image = null;
          _loading = false;
          _error = 'Sesi pengguna berubah.';
        });
      }
    }, onError: (Object _) {});
    unawaited(_load());
  }

  @override
  void dispose() {
    _auth?.cancel();
    _nama.dispose();
    _harga.dispose();
    _deskripsi.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted || !_sameUser) {
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await MenuService.getSellerMenus(_owner!);
      if (!mounted || !_sameUser) {
        return;
      }
      if (data.kantin?.isApproved != true) {
        throw StateError('Kantin tidak dapat mengubah menu.');
      }
      MenuModel? menu;
      if (_editing) {
        final matches = data.menus.where((m) => m.id == widget.menuId);
        if (matches.length != 1) {
          throw StateError('Menu tidak ditemukan.');
        }
        menu = matches.single;
      }
      _nama.text = menu?.nama ?? '';
      _harga.text = menu?.harga.toString() ?? '';
      _deskripsi.text = menu?.deskripsi ?? '';
      setState(() {
        _kantin = data.kantin;
        _menu = menu;
        _category = menu?.kategori ?? MenuCategory.makanan;
        _available = menu?.tersedia ?? true;
        _remove = false;
        _image = null;
      });
    } catch (_) {
      if (mounted && _sameUser) {
        setState(() {
          _kantin = null;
          _menu = null;
          _error = 'Menu tidak dapat diubah atau gagal dimuat.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _pick() async {
    if (!_enabled) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      final source = await ImagePickerSheet.show(context);
      if (!mounted ||
          !_sameUser ||
          source == null ||
          source == AppPhotoSource.google) {
        return;
      }
      final image = await ImageService.pickAndProcess(
        context: context,
        source: source == AppPhotoSource.camera
            ? ImageSource.camera
            : ImageSource.gallery,
        type: AppImageType.menu,
      );
      if (mounted && _sameUser && image != null) {
        setState(() {
          _image = image;
          _remove = false;
        });
      }
    } catch (_) {
      if (mounted && _sameUser) {
        _message('Foto gagal diproses. Silakan coba lagi.');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _mirror() async {
    final image = _image;
    if (!_enabled || image == null) {
      return;
    }
    setState(() => _busy = true);
    try {
      final result = await ImageService.mirrorImage(
        image: image,
        type: AppImageType.menu,
      );
      if (mounted && _sameUser) {
        setState(() => _image = result);
      }
    } catch (_) {
      if (mounted && _sameUser) {
        _message('Foto gagal dibalik.');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _save() async {
    if (!_enabled || _form.currentState?.validate() != true) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      await MenuService.save(
        owner: _owner!,
        kantinId: _kantin!.id,
        expected: _menu,
        nama: _nama.text,
        kategori: _category,
        deskripsi: _deskripsi.text,
        harga: int.parse(_harga.text),
        tersedia: _available,
        newImage: _image,
        removeImage: _remove,
      );
      if (!mounted || !_sameUser) {
        return;
      }
      _message(
        _editing ? 'Menu berhasil diperbarui.' : 'Menu berhasil ditambahkan.',
      );
      Navigator.pop(context, true);
    } catch (_) {
      if (mounted && _sameUser) {
        setState(() => _uncertain = true);
        _message(
          'Penyimpanan belum terkonfirmasi. Kembali ke daftar untuk memeriksa hasil sebelum mencoba lagi.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      appBar: AppHeader(title: Text(_editing ? 'Edit Menu' : 'Tambah Menu')),
      body: SellerMenuBackground(child: _content()),
    ),
  );

  Widget _content() {
    if (_loading) {
      return const AppLoading(message: 'Memuat informasi menu...');
    }
    if (_error != null) {
      return AppErrorState(message: _error!, onRetry: _sameUser ? _load : null);
    }
    return Form(
      key: _form,
      child: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        children: [
          const Text('Foto Menu', style: AppTypography.sectionTitle),
          const SizedBox(height: 10),
          _photoCard(),
          const SizedBox(height: 22),
          const Text('Informasi Menu', style: AppTypography.sectionTitle),
          const SizedBox(height: 12),
          AppDecoratedCard(
            showBorder: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _label('Nama menu'),
                TextFormField(
                  controller: _nama,
                  enabled: _enabled,
                  maxLength: 100,
                  textCapitalization: TextCapitalization.words,
                  decoration: _input('Contoh: Nasi Ayam Geprek'),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Nama menu wajib diisi.'
                      : null,
                ),
                const SizedBox(height: 14),
                _label('Kategori'),
                DropdownButtonFormField<MenuCategory>(
                  value: _category,
                  isExpanded: true,
                  decoration: _input('Pilih kategori'),
                  items: MenuCategory.values
                      .map(
                        (c) => DropdownMenuItem(value: c, child: Text(c.label)),
                      )
                      .toList(),
                  onChanged: _enabled
                      ? (value) {
                          if (value != null) {
                            setState(() => _category = value);
                          }
                        }
                      : null,
                ),
                const SizedBox(height: 18),
                _label('Harga'),
                TextFormField(
                  controller: _harga,
                  enabled: _enabled,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(8),
                  ],
                  decoration: _input('15000').copyWith(prefixText: 'Rp '),
                  validator: (v) {
                    final price = int.tryParse(v ?? '');
                    if (price == null ||
                        price <= 0 ||
                        price > MenuService.maxPrice) {
                      return 'Masukkan harga yang valid.';
                    }
                    return null;
                  },
                  onChanged: (_) => setState(() {}),
                ),
                if ((int.tryParse(_harga.text) ?? 0) > 0) ...[
                  const SizedBox(height: 6),
                  Text(
                    MenuModel.rupiah(int.parse(_harga.text)),
                    style: AppTypography.caption.copyWith(
                      color: AppTheme.accent,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                _label('Deskripsi'),
                TextFormField(
                  controller: _deskripsi,
                  enabled: _enabled,
                  minLines: 3,
                  maxLines: 5,
                  maxLength: 1000,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: _input(
                    'Ceritakan isi atau ciri khas menu ini...',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (!_editing)
            AppDecoratedCard(
              showBorder: true,
              child: Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Menu tersedia', style: AppTypography.cardTitle),
                        SizedBox(height: 4),
                        Text(
                          'Menu dapat dipesan saat kantin buka.',
                          style: AppTypography.description,
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: _available,
                    thumbColor: const WidgetStatePropertyAll(Colors.white),
                    trackColor: WidgetStateProperty.resolveWith(
                      (states) => states.contains(WidgetState.selected)
                          ? AppTheme.success
                          : AppTheme.divider,
                    ),
                    onChanged: _enabled
                        ? (v) => setState(() => _available = v)
                        : null,
                  ),
                ],
              ),
            )
          else
            const Text(
              'Ketersediaan dapat diubah melalui toggle di daftar menu.',
              style: AppTypography.description,
            ),
          const SizedBox(height: 24),
          if (_uncertain) ...[
            const Text(
              'Hasil penyimpanan belum terkonfirmasi. Periksa daftar menu sebelum mengulangi perubahan.',
              style: AppTypography.description,
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: _busy ? null : () => Navigator.pop(context),
              child: const Text('Kembali ke Daftar Menu'),
            ),
            const SizedBox(height: 10),
          ],
          ElevatedButton.icon(
            onPressed: _enabled ? _save : null,
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check_rounded),
            label: Text(_busy ? 'Mohon tunggu...' : 'Simpan Menu'),
          ),
        ],
      ),
    );
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(text, style: AppTypography.cardTitle),
  );

  InputDecoration _input(String hint) => InputDecoration(
    hintText: hint,
    hintStyle: AppTypography.description.copyWith(
      color: AppTheme.textSecondary,
    ),
    filled: true,
    fillColor: AppTheme.background,
  );

  Widget _photoCard() {
    final image = _image;
    final path = _remove ? null : _menu?.imageUrl;
    return AppDecoratedCard(
      showBorder: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 240),
              child: AspectRatio(
                aspectRatio: 1,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: image != null
                      ? Image.memory(image.bytes, fit: BoxFit.cover)
                      : AppNetworkImage(path: path, type: AppImageType.menu),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            image == null
                ? 'Foto persegi • 800 × 800 px'
                : '${image.width} × ${image.height} px • ${image.sizeKb.toStringAsFixed(0)} KB',
            textAlign: TextAlign.center,
            style: AppTypography.description,
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: _enabled ? _pick : null,
            icon: const Icon(Icons.add_a_photo_outlined),
            label: Text(
              image != null || path != null ? 'Ganti Foto' : 'Pilih Foto',
            ),
          ),
          if (image != null || path != null || _remove) ...[
            const SizedBox(height: 6),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              children: [
                if (image != null)
                  TextButton.icon(
                    onPressed: _enabled ? _mirror : null,
                    icon: const Icon(Icons.flip_rounded),
                    label: const Text('Mirror'),
                  ),
                if (image != null || path != null)
                  TextButton.icon(
                    onPressed: _enabled
                        ? () => setState(() {
                            _image = null;
                            _remove = _menu?.imageUrl != null;
                          })
                        : null,
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Hapus foto'),
                  ),
                if (_menu?.imageUrl != null && (image != null || _remove))
                  TextButton(
                    onPressed: _enabled
                        ? () => setState(() {
                            _image = null;
                            _remove = false;
                          })
                        : null,
                    child: const Text('Gunakan foto lama'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
