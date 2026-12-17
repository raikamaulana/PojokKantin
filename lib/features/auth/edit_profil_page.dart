
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/services/google_photo_service.dart';
import '../../core/models/user_profile.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/profile_service.dart';
import '../../core/validators/profile_validator.dart';
import '../../core/models/image_config.dart';
import '../../core/services/image_service.dart';
import '../../shared/image_picker_sheet.dart';
import '../../shared/app_text_field.dart';
import '../../shared/app_header.dart';
import '../../core/app_gradients.dart';
import '../../core/app_typography.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/theme.dart';
import '../../shared/app_background.dart';
import '../../shared/app_decorated_card.dart';
import '../../shared/app_section_header.dart';
import '../../shared/app_loading.dart';
import '../../shared/app_error_state.dart';
import '../../shared/app_network_image.dart';

class EditProfilPage extends StatefulWidget {
  const EditProfilPage({super.key});

  @override
  State<EditProfilPage> createState() =>
      _EditProfilPageState();
}

class _EditProfilPageState
    extends State<EditProfilPage> {
  final _formKey = GlobalKey<FormState>();

  final _namaController = TextEditingController();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _npmController = TextEditingController();
  final _nomorHpController = TextEditingController();

  UserProfile? _profile;

  String? _identitas;
  String? _errorMessage;

  bool _isLoading = true;
  bool _isSaving = false;

  bool _isMahasiswa = false;
  bool _isPegawaiUnsika = false;

  ProcessedImage? _selectedImage;
  ProcessedImage? _originalImage;
  ProcessedImage? _mirroredImage;

  bool _isMirrored = false;
  bool _isProcessingImage = false;
  bool _removeExistingImage = false;
  bool get _hasExistingImage =>
      _profile?.imageUrl != null &&
      _profile!.imageUrl!.trim().isNotEmpty;

  bool get _isBusy =>
      _isLoading ||
      _isSaving ||
      _isProcessingImage;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _namaController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _npmController.dispose();
    _nomorHpController.dispose();

    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // Mengambil profil pengguna dari Supabase.
  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _profile = null;
    });

    try {
      final profile =
          await ProfileService.getMyProfile();

      if (!mounted) return;

      if (AuthService.currentUser?.id != profile.id) {
        throw StateError(
          'Session pengguna telah berubah.',
        );
      }

      final email =
          profile.email.trim().toLowerCase();

      final domain = email.split('@').last;

      setState(() {
        _profile = profile;

        _namaController.text = profile.nama;
        _usernameController.text =
            profile.username ?? '';

        _emailController.text = profile.email;
        _npmController.text = profile.npm ?? '';
        _nomorHpController.text =
            profile.nomorHp ?? '';

        _isMahasiswa =
            domain == 'student.unsika.ac.id';

        _isPegawaiUnsika = !_isMahasiswa &&
            (domain == 'unsika.ac.id' ||
                domain.endsWith('.unsika.ac.id'));

        // Tentukan identitas berdasarkan email.
        if (_isMahasiswa) {
          _identitas = RegExp(
            r'^[0-9]{13}$',
          ).hasMatch(_npmController.text)
              ? 'mahasiswa'
              : null;
        } else if (_isPegawaiUnsika) {
          final savedIdentity = profile.identitas;

          _identitas =
              savedIdentity == 'dosen' ||
                      savedIdentity == 'staf'
                  ? savedIdentity
                  : null;
        } else {
          _identitas = 'umum';
        }
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _errorMessage =
            'Gagal memuat data profil. '
            'Periksa koneksi internet.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }
  
  // Memilih dan memproses foto profil.
  Future<void> _pickProfileImage() async {
    if (_isBusy) return;

    final profileId = _profile?.id;

    if (profileId == null) return;

    FocusScope.of(context).unfocus();

    final source = await ImagePickerSheet.show(
      context,
      showGoogleOption:
          GooglePhotoService.isAvailable,
    );

    if (source == null || !mounted || _isBusy) {
      return;
    }

    if (AuthService.currentUser?.id != profileId) {
      _showMessage(
        'Session pengguna telah berubah.',
      );
      return;
    }

    setState(() {
      _isProcessingImage = true;
    });

    try {
      final ProcessedImage? processedImage;

      if (source == AppPhotoSource.google) {
        // Mengambil foto dari akun Google.
        processedImage =
            await GooglePhotoService.fetchProfilePhoto();
      } else {
        // Kamera dan galeri menggunakan
        // ImageService seperti sebelumnya.
        final imageSource =
            source == AppPhotoSource.camera
                ? ImageSource.camera
                : ImageSource.gallery;

        processedImage =
            await ImageService.pickAndProcess(
          context: context,
          source: imageSource,
          type: AppImageType.profile,
        );
      }

      if (!mounted) return;

      if (AuthService.currentUser?.id != profileId) {
        _showMessage(
          'Session pengguna telah berubah.',
        );
        return;
      }

      if (processedImage == null) return;

      setState(() {
        _selectedImage = processedImage;
        _originalImage = processedImage;
        _mirroredImage = null;
        _isMirrored = false;
        _removeExistingImage = false;
      });

      if (source == AppPhotoSource.google) {
        _showMessage(
          'Foto Google siap disimpan.',
        );
      }
    } on TimeoutException {
      if (!mounted) return;

      _showMessage(
        'Pengambilan foto terlalu lama. '
        'Silakan coba kembali.',
      );
    } catch (e) {
      if (!mounted) return;

      debugPrint(
        '[ProfilePhoto] Error type: ${e.runtimeType}',
      );

      debugPrint(
        '[ProfilePhoto] Error detail: $e',
      );

      if (source == AppPhotoSource.google) {
        _showMessage(
          'Foto Google tidak dapat diambil. '
          'Coba kembali atau gunakan galeri.',
        );
      } else {
        _showMessage(
          'Foto gagal diproses. '
          'Silakan pilih gambar lain.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isProcessingImage = false;
        });
      }
    }
  }

  // Membalik atau mengembalikan orientasi foto.
  Future<void> _mirrorProfileImage() async {
    if (_isBusy || _originalImage == null) return;

    // Kembalikan foto ke orientasi awal.
    if (_isMirrored) {
      setState(() {
        _selectedImage = _originalImage;
        _isMirrored = false;
      });

      return;
    }

    // Gunakan hasil mirror yang sudah tersedia.
    if (_mirroredImage != null) {
      setState(() {
        _selectedImage = _mirroredImage;
        _isMirrored = true;
      });

      return;
    }

    setState(() {
      _isProcessingImage = true;
    });

    try {
      final mirrored =
          await ImageService.mirrorImage(
        image: _originalImage!,
        type: AppImageType.profile,
      );

      if (!mounted) return;

      setState(() {
        _mirroredImage = mirrored;
        _selectedImage = mirrored;
        _isMirrored = true;
      });
    } catch (_) {
      if (!mounted) return;

      _showMessage(
        'Gagal membalik foto.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isProcessingImage = false;
        });
      }
    }
  }

  // Membatalkan foto yang baru dipilih.
  void _clearSelectedImage() {
    if (_isBusy) return;

    setState(() {
      _selectedImage = null;
      _originalImage = null;
      _mirroredImage = null;
      _isMirrored = false;
      _removeExistingImage = false;
    });
  }

  // Menandai foto lama untuk dihapus.
  Future<void> _removeProfileImage() async {
    if (_isBusy || !_hasExistingImage) return;

    final confirmed = await showDialog<bool>(
      context: context,

      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),

          icon: const Icon(
            Icons.delete_outline_rounded,
            color: AppTheme.error,
            size: 36,
          ),

          title: const Text('Hapus Foto Profil?'),

          content: const Text(
            'Foto profil akan dihapus setelah kamu '
            'menekan Simpan Perubahan.',
            textAlign: TextAlign.center,
          ),

          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Batal'),
            ),

            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },

              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.error,
                foregroundColor: Colors.white,
              ),

              child: const Text('Hapus Foto'),
            ),
          ],
        );
      },
    );

    if (!mounted || confirmed != true || _isBusy) {
      return;
    }

    setState(() {
      _selectedImage = null;
      _originalImage = null;
      _mirroredImage = null;
      _isMirrored = false;
      _removeExistingImage = true;
    });
  }

  void _undoRemoveProfileImage() {
    if (_isBusy) return;

    setState(() {
      _removeExistingImage = false;
    });
  }

  // Menyimpan perubahan profil.
  Future<void> _saveProfile() async {
    if (_isBusy || _profile == null) return;
    if (!_formKey.currentState!.validate()) {
      return;
    }
    if (_identitas == null) {
      _showMessage(
        'Identitas pengguna belum valid.',
      );
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _isSaving = true;
    });

    try {
      final updatedProfile =
          await ProfileService.updateProfile(
        profileId: _profile!.id,
        nama: _namaController.text,
        username: _usernameController.text,
        nomorHp: _nomorHpController.text,
        identitas: _identitas!,

        newImage: _selectedImage,
        removeImage: _removeExistingImage,
      );

      if (!mounted) return;

      if (AuthService.currentUser?.id !=
          updatedProfile.id) {
        _showMessage(
          'Session pengguna telah berubah.',
        );
        return;
      }

      setState(() {
        _profile = updatedProfile;
        _selectedImage = null;
        _originalImage = null;
        _mirroredImage = null;
        _isMirrored = false;
        _removeExistingImage = false;
      });

      if (!updatedProfile.profileCompleted) {
        _showMessage(
          'Data tersimpan, tetapi profil belum lengkap. '
          'Silakan periksa kembali informasi akun.',
        );
        return;
      }

      _showMessage(
        'Perubahan profil berhasil disimpan.',
      );

      Navigator.pop(context, true);
    } on PostgrestException catch (e) {
      if (!mounted) return;

      switch (e.code) {
        case '23505':
          _showMessage(
            'Username sudah digunakan. '
            'Silakan pilih username lain.',
          );
          break;

        case '23514':
          _showMessage(
            'Format data profil tidak sesuai.',
          );
          break;

        case '42501':
          _showMessage(
            'Kamu tidak memiliki izin '
            'untuk mengubah data ini.',
          );
          break;

        case 'PGRST116':
          _showMessage(
            'Profil tidak ditemukan atau sudah berubah '
            'di perangkat lain. Buka kembali Edit Profil.',
          );
          break;

        default:
          _showMessage(
            'Gagal menyimpan perubahan. '
            '${e.message}',
          );
      }
    } on StorageException catch (_) {
      if (!mounted) return;
      _showMessage(
        'Gagal mengunggah foto profil. '
        'Periksa koneksi dan coba lagi.',
      );  
    } catch (_) {
      if (!mounted) return;
      _showMessage(
        'Gagal menyimpan perubahan. '
        'Periksa koneksi atau session akun.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  // Label identitas pengguna.
  String get _identityLabel {
    switch (_identitas) {
      case 'mahasiswa':
        return 'Mahasiswa';

      case 'dosen':
        return 'Dosen';

      case 'staf':
        return 'Staf';

      case 'umum':
        return 'Umum';

      default:
        return 'Belum ditentukan';
    }
  }
  
  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isSaving && !_isProcessingImage,

      child: Scaffold(
        appBar: AppHeader(
          title: const Text('Edit Profil'),

          automaticallyImplyLeading:
              !_isSaving && !_isProcessingImage,
        ),

        body: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.hardEdge,

          children: [
            // Background tetap seperti HomePage.
            Positioned(
              top: 0,
              left: 0,
              right: 0,

              height: MediaQuery.sizeOf(context).height,

              child: const IgnorePointer(
                child: AppBackground(
                  variant:
                      AppBackgroundVariant.abstractOverlay,

                  overlayColor: AppTheme.primary,
                  overlayOpacity: 0.12,

                  child: SizedBox.shrink(),
                ),
              ),
            ),

            // Konten menyesuaikan ukuran keyboard.
            SafeArea(
              child: _isLoading
                  ? const AppLoading(
                      message: 'Menyiapkan profilmu...',
                    )
                  : _errorMessage != null
                      ? _buildError()
                      : _profile == null
                          ? AppErrorState(
                              title:
                                  'Profil Tidak Tersedia',

                              message:
                                  'Informasi profil belum tersedia.',

                              onRetry: _loadProfile,
                            )
                          : _buildForm(),
            ),
          ],
        ),
      ),
    );
  }
  
  // Card pengelolaan foto profil.
  Widget _buildPhotoCard() {
    final hasSavedPhoto = _hasExistingImage && !_removeExistingImage;
    final hasPreview = _selectedImage != null;
    final hasPhoto = hasPreview || hasSavedPhoto;
    final hasGooglePhoto = GooglePhotoService.isAvailable;

    return AppDecoratedCard(
      variant: AppCardVariant.blush,
      radius: AppSpacing.heroRadius,

      showAbstract: true,
      overlayColor: AppTheme.primary,
      overlayOpacity: 0.12,

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.stretch,

        children: [
          Center(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  padding: const EdgeInsets.all(4),

                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white,
                      width: 3,
                    ),
                  ),

                  child: ClipOval(
                    child: SizedBox(
                      width: 100,
                      height: 100,

                      child: hasPreview
                          ? Image.memory(
                              _selectedImage!.bytes,
                              fit: BoxFit.cover,
                            )
                          : AppNetworkImage(
                              path: hasSavedPhoto
                                  ? _profile?.imageUrl
                                  : null,

                              type: AppImageType.profile,
                              backgroundColor: Colors.white,
                            ),
                    ),
                  ),
                ),

                Positioned(
                  right: -3,
                  bottom: -3,

                  child: IconButton.filled(
                    tooltip: 'Ganti foto profil',

                    onPressed: _isBusy
                        ? null
                        : _pickProfileImage,

                    icon: const Icon(
                      Icons.camera_alt_outlined,
                      size: 20,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          const Text(
            'Foto Profil',
            textAlign: TextAlign.center,
            style: AppTypography.sectionTitle,
          ),

          const SizedBox(height: 4),

          Text(
            hasPreview
                ? 'Foto baru siap disimpan.'
                : _removeExistingImage
                    ? 'Foto akan dihapus setelah '
                        'perubahan disimpan.'
                    : hasSavedPhoto
                        ? 'Foto profilmu sudah tersimpan.'
                        : 'Tambahkan foto agar akunmu '
                            'lebih personal.',

            textAlign: TextAlign.center,

            style: AppTypography.description.copyWith(
              color: AppTheme.textSecondary,
            ),
          ),

          const SizedBox(height: 16),

          if (hasGooglePhoto && !hasPreview) ...[
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),

              decoration: BoxDecoration(
                color: Colors.white.withValues(
                  alpha: 0.60,
                ),

                borderRadius: BorderRadius.circular(12),

                border: Border.all(
                  color: AppTheme.divider,
                ),
              ),

              child: Row(
                mainAxisAlignment:
                    MainAxisAlignment.center,

                children: [
                  const Icon(
                    Icons.link_rounded,
                    color: AppTheme.primary,
                    size: 18,
                  ),

                  const SizedBox(width: 8),

                  Flexible(
                    child: Text(
                      'Foto akun Google tersedia.',

                      style:
                          AppTypography.caption.copyWith(
                        color: AppTheme.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),
          ],

          if (_isProcessingImage)
            const AppLoading(
              message: 'Memproses foto...',
            )
          else ...[
            FilledButton.icon(
              onPressed: _isBusy
                  ? null
                  : _pickProfileImage,

              icon: const Icon(
                Icons.photo_camera_outlined,
              ),

              label: Text(
                hasPhoto
                    ? 'Ganti Foto'
                    : 'Tambah Foto',
              ),
            ),

            // Foto baru yang belum disimpan.
            if (hasPreview) ...[
              const SizedBox(height: 12),

              Text(
                '${_selectedImage!.width} × '
                '${_selectedImage!.height} px'
                ' • JPEG • '
                '${_selectedImage!.sizeKb.toStringAsFixed(1)} KB',

                textAlign: TextAlign.center,
                style: AppTypography.caption,
              ),

              const SizedBox(height: 12),

              OutlinedButton.icon(
                onPressed: _isBusy
                    ? null
                    : _mirrorProfileImage,

                icon: const Icon(Icons.flip_rounded),

                label: Text(
                  _isMirrored
                      ? 'Kembalikan Foto'
                      : 'Mirror Foto',
                ),

                style: OutlinedButton.styleFrom(
                  backgroundColor:
                      Colors.white.withValues(
                    alpha: 0.65,
                  ),
                ),
              ),

              TextButton.icon(
                onPressed: _isBusy
                    ? null
                    : _clearSelectedImage,

                icon: const Icon(Icons.close_rounded),

                label: const Text(
                  'Batalkan Foto Baru',
                ),

                style: TextButton.styleFrom(
                  foregroundColor: AppTheme.error,
                ),
              ),
            ],

            // Foto yang sudah tersimpan.
            if (hasSavedPhoto && !hasPreview)
              TextButton.icon(
                onPressed: _isBusy
                    ? null
                    : _removeProfileImage,

                icon: const Icon(
                  Icons.delete_outline_rounded,
                ),

                label: const Text(
                  'Hapus Foto Profil',
                ),

                style: TextButton.styleFrom(
                  foregroundColor: AppTheme.error,
                ),
              ),

            // Foto ditandai untuk dihapus.
            if (_removeExistingImage)
              TextButton.icon(
                onPressed: _isBusy
                    ? null
                    : _undoRemoveProfileImage,

                icon: const Icon(Icons.undo_rounded),

                label: const Text(
                  'Batalkan Penghapusan',
                ),
              ),
          ],

          if (_isSaving) ...[
            const SizedBox(height: 12),

            const LinearProgressIndicator(),

            const SizedBox(height: 8),

            const Text(
              'Menyimpan perubahan...',
              textAlign: TextAlign.center,
              style: AppTypography.caption,
            ),
          ],
        ],
      ),
    );
  }
  
  // Form pengeditan profil.
  Widget _buildForm() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(
        AppSpacing.pagePadding,
      ),

      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: 600,
          ),

          child: Form(
            key: _formKey,

            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.stretch,

              children: [
                // Sapaan dekoratif menggunakan Kalam.
                Text(
                  'Tampilkan versi terbaikmu!',

                  style: AppTypography.handwritten.copyWith(
                    color: AppTheme.primary,
                    fontSize: 24,
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  'Kelola foto dan informasi pribadi akunmu.',

                  style: AppTypography.description.copyWith(
                    color: AppTheme.textSecondary,
                  ),
                ),

                const SizedBox(height: 20),

                // Card foto profil.
                _buildPhotoCard(),

                const SizedBox(
                  height: AppSpacing.sectionGap,
                ),

                // Card informasi pribadi.
                AppDecoratedCard(
                  variant: AppCardVariant.white,
                  showBorder: true,
                  showShadow: true,

                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.stretch,

                    children: [
                      const AppSectionHeader(
                        title: 'Informasi Pribadi',
                        subtitle:
                            'Informasi yang dapat kamu ubah.',
                      ),

                      const SizedBox(height: 20),

                      AppTextField(
                        label: 'Nama Lengkap',
                        controller: _namaController,
                        enabled: !_isBusy,

                        prefixIcon: const Icon(
                          Icons.person_outline,
                        ),

                        validator:
                            ProfileValidator.validateNama,
                      ),

                      const SizedBox(height: 16),

                      AppTextField(
                        label: 'Username',
                        controller: _usernameController,
                        enabled: !_isBusy,

                        hint: 'contoh: pengguna_01',

                        prefixIcon: const Icon(
                          Icons.alternate_email,
                        ),

                        validator:
                            ProfileValidator.validateUsername,
                      ),

                      const SizedBox(height: 16),

                      AppTextField(
                        label: 'Nomor HP',
                        controller: _nomorHpController,
                        enabled: !_isBusy,

                        hint: '08xxxxxxxxxx',
                        keyboardType: TextInputType.phone,

                        prefixIcon: const Icon(
                          Icons.phone_outlined,
                        ),

                        validator:
                            ProfileValidator.validateNomorHp,
                      ),
                    ],
                  ),
                ),

                const SizedBox(
                  height: AppSpacing.sectionGap,
                ),

                // Card identitas akun.
                AppDecoratedCard(
                  variant: AppCardVariant.cream,

                  showAbstract: true,
                  overlayColor: AppTheme.primary,
                  overlayOpacity: 0.07,

                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.stretch,

                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.verified_user_outlined,
                            color: AppTheme.primary,
                            size: 24,
                          ),

                          SizedBox(width: 10),

                          Expanded(
                            child: Text(
                              'Identitas Akun',
                              style: AppTypography.sectionTitle,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 6),

                      Text(
                        'Identitas mengikuti email akun terdaftar.',

                        style: AppTypography.description.copyWith(
                          color: AppTheme.textSecondary,
                        ),
                      ),

                      const SizedBox(height: 20),

                      _readOnlyField(
                        controller: _emailController,
                        label: 'Email',
                        icon: Icons.email_outlined,
                        helperText:
                            'Email tidak dapat diubah.',
                      ),

                      const SizedBox(height: 16),

                      if (_isPegawaiUnsika)
                        DropdownButtonFormField<String>(
                          value: _identitas,

                          isExpanded: true,

                          decoration: _identityDecoration(
                            label: 'Identitas',
                            icon: Icons.badge_outlined,
                          ),

                          items: const [
                            DropdownMenuItem(
                              value: 'dosen',
                              child: Text('Dosen'),
                            ),

                            DropdownMenuItem(
                              value: 'staf',
                              child: Text('Staf'),
                            ),
                          ],

                          onChanged: _isBusy
                              ? null
                              : (value) {
                                  setState(() {
                                    _identitas = value;
                                  });
                                },

                          validator: (value) {
                            if (value == null) {
                              return 'Pilih identitas.';
                            }

                            return null;
                          },
                        )
                      else
                        InputDecorator(
                          decoration: _identityDecoration(
                            label: 'Identitas',
                            icon: Icons.badge_outlined,
                            isLocked: true,
                          ),

                          child: Text(_identityLabel),
                        ),

                      if (_isMahasiswa) ...[
                        const SizedBox(height: 16),

                        _readOnlyField(
                          controller: _npmController,
                          label: 'NPM',
                          icon: Icons.school_outlined,
                          helperText:
                              'NPM mengikuti email mahasiswa.',
                        ),

                        if (_identitas == null) ...[
                          const SizedBox(height: 8),

                          const Text(
                            'NPM tidak valid. '
                            'Silakan hubungi admin.',

                            style: TextStyle(
                              color: AppTheme.error,
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),

                const SizedBox(
                  height: AppSpacing.sectionGap,
                ),

                FilledButton.icon(
                  onPressed: _isBusy ||
                          (_isMahasiswa &&
                              _identitas == null)
                      ? null
                      : _saveProfile,

                  icon: _isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,

                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(Icons.save_outlined),

                  label: Text(
                    _isSaving
                        ? 'Menyimpan...'
                        : 'Simpan Perubahan',
                  ),

                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),

                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        AppSpacing.buttonRadius,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                OutlinedButton(
                  onPressed: _isBusy
                      ? null
                      : () {
                          Navigator.pop(context);
                        },

                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),

                    backgroundColor: Colors.white,

                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        AppSpacing.buttonRadius,
                      ),
                    ),
                  ),

                  child: const Text('Batal'),
                ),

                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _identityDecoration({
    required String label,
    required IconData icon,
    String? helperText,
    bool isLocked = false,
  }) {
    return InputDecoration(
      labelText: label,
      helperText: helperText,
      helperMaxLines: 2,

      filled: true,
      fillColor: Colors.white,

      prefixIcon: Icon(
        icon,
        color: AppTheme.primary,
      ),

      suffixIcon: isLocked
          ? const Icon(
              Icons.lock_outline,
              color: AppTheme.textSecondary,
            )
          : null,

      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(
          AppSpacing.inputRadius,
        ),
      ),

      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(
          AppSpacing.inputRadius,
        ),
        borderSide: const BorderSide(
          color: AppTheme.divider,
        ),
      ),
    );
  }

  // Field yang tidak dapat diubah.
  Widget _readOnlyField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? helperText,
  }) {
    return TextFormField(
      controller: controller,

      readOnly: true,

      decoration: _identityDecoration(
        label: label,
        icon: icon,
        helperText: helperText,
        isLocked: true,
      ),
    );
  }

  // Tampilan jika gagal mengambil data.
  Widget _buildError() {
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppErrorState(
              title: 'Gagal Memuat Profil',

              message: _errorMessage ??
                  'Periksa koneksi internetmu.',

              onRetry: _loadProfile,
            ),

            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: const Text('Kembali'),
            ),
          ],
        ),
      ),
    );
  }
}
