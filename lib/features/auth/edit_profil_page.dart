
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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

    FocusScope.of(context).unfocus();

    final source = await ImagePickerSheet.show(context);

    if (source == null || !mounted || _isBusy) return;

    setState(() {
      _isProcessingImage = true;
    });

    try {
      final processedImage =
          await ImageService.pickAndProcess(
        context: context,
        source: source,
        type: AppImageType.profile,
      );

      if (!mounted) return;

      if (processedImage == null) return;

      setState(() {
        _selectedImage = processedImage;
        _originalImage = processedImage;
        _mirroredImage = null;
        _isMirrored = false;
      });
    } catch (_) {
      if (!mounted) return;

      _showMessage(
        'Foto gagal diproses. '
        'Silakan pilih gambar lain.',
      );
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
    });
  }

  // Menyimpan perubahan profil.
  Future<void> _saveProfile() async {
    if (_isBusy || _profile == null) return;
    if (_selectedImage != null) {
      _showMessage(
        'Foto masih berupa preview. '
        'Batalkan foto untuk menyimpan data profil.',
      );
      return;
    }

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
      );

      if (!mounted) return;

      if (AuthService.currentUser?.id !=
          updatedProfile.id) {
        _showMessage(
          'Session pengguna telah berubah.',
        );
        return;
      }

      if (!updatedProfile.profileCompleted) {
        setState(() {
          _profile = updatedProfile;
        });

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
            'Profil tidak ditemukan atau '
            'session sudah tidak berlaku.',
          );
          break;

        default:
          _showMessage(
            'Gagal menyimpan perubahan. '
            '${e.message}',
          );
      }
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
          automaticallyImplyLeading: !_isSaving && !_isProcessingImage,
        ),

        body: AppBackground(
          variant: AppBackgroundVariant.abstractOverlay,
          overlayColor: AppTheme.primary,
          overlayOpacity: 0.12,

          child: SafeArea(
            child: _isLoading
                ? const AppLoading(
                    message: 'Menyiapkan profilmu...',
                  )
                : _errorMessage != null
                    ? _buildError()
                    : _profile == null
                        ? AppErrorState(
                            title: 'Profil Tidak Tersedia',
                            message:
                                'Informasi profil belum tersedia.',
                            onRetry: _loadProfile,
                          )
                        : _buildForm(),
          ),
        ),
      ),
    );
  }

  // Card pengelolaan foto profil.
  Widget _buildPhotoCard() {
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

                  child: CircleAvatar(
                    radius: 50,
                    backgroundColor: Colors.white,

                    backgroundImage: _selectedImage == null
                        ? null
                        : MemoryImage(
                            _selectedImage!.bytes,
                          ),

                    child: _selectedImage == null
                        ? const Icon(
                            Icons.person_rounded,
                            size: 55,
                            color: AppTheme.primary,
                          )
                        : null,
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

          Text(
            'Foto Profil',
            textAlign: TextAlign.center,
            style: AppTypography.sectionTitle,
          ),

          const SizedBox(height: 4),

          Text(
            'Tambahkan foto agar akunmu lebih personal.',
            textAlign: TextAlign.center,

            style: AppTypography.description.copyWith(
              color: AppTheme.textSecondary,
            ),
          ),

          const SizedBox(height: 16),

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
                _selectedImage == null
                    ? 'Tambah Foto'
                    : 'Ganti Foto',
              ),
            ),

            if (_selectedImage != null) ...[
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

                icon: const Icon(
                  Icons.flip_rounded,
                ),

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

                icon: const Icon(
                  Icons.delete_outline,
                ),

                label: const Text('Batalkan Foto'),

                style: TextButton.styleFrom(
                  foregroundColor: AppTheme.error,
                ),
              ),

              Text(
                'Foto masih berupa preview '
                'dan belum diunggah.',

                textAlign: TextAlign.center,

                style: AppTypography.description.copyWith(
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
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
