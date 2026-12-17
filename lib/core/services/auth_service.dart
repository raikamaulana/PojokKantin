import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'supabase_service.dart';

class AuthService {
  AuthService._();

  static final SupabaseClient _client = SupabaseService.client;

  // Mendapatkan pengguna yang sedang login.
  static User? get currentUser => _client.auth.currentUser;

  // Mendapatkan session pengguna.
  static Session? get currentSession => _client.auth.currentSession;

  // Memeriksa apakah pengguna memiliki session.
  static bool get isLoggedIn => currentSession != null;

  // Memeriksa apakah akun terhubung dengan Google.
  static bool get hasGoogleIdentity {
    final identities = currentUser?.identities;

    return identities?.any(
          (identity) => identity.provider == 'google',
        ) ??
        false;
  }

  // Mengambil URL foto dari identitas Google.
  static String? get googlePhotoUrl {
    final user = currentUser;

    if (user == null || !hasGoogleIdentity) {
      return null;
    }

    String? validateUrl(dynamic value) {
      if (value is! String || value.trim().isEmpty) {
        return null;
      }

      final uri = Uri.tryParse(value);

      if (uri == null || uri.scheme != 'https') {
        return null;
      }

      final host = uri.host.toLowerCase();

      final isGoogleHost =
          host == 'googleusercontent.com' ||
          host.endsWith('.googleusercontent.com');

      if (!isGoogleHost) return null;

      return uri.toString();
    }

    // Prioritaskan metadata identitas Google.
    for (final identity in user.identities ?? []) {
      if (identity.provider != 'google') continue;

      final data = identity.identityData;

      final url =
          validateUrl(data?['avatar_url']) ??
          validateUrl(data?['picture']);

      if (url != null) return url;
    }

    // Fallback ke metadata pengguna.
    final metadata = user.userMetadata;

    return validateUrl(metadata?['avatar_url']) ??
        validateUrl(metadata?['picture']);
  }

  // Memulihkan session saat aplikasi dibuka kembali.
  static Future<bool> restoreSession() async {
    final session = currentSession;
    if (session == null) { 
      return false; 
    }

    // Perbarui session jika access token kedaluwarsa.
    if (session.isExpired) {
      final response = await _client.auth.refreshSession();
      return response.session != null;
    }
    return true;
  }

  // Mendengarkan perubahan Authentication.
  static Stream<AuthState> get authStateChanges =>
      _client.auth.onAuthStateChange;

  // Login menggunakan email dan password.
  static Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    return await _client.auth.signInWithPassword(
      email: email.trim().toLowerCase(),
      password: password,
    );
  }

  // Login atau register menggunakan akun Google.
  static Future<bool> signInWithGoogle() async {
    final isAndroid =
        defaultTargetPlatform == TargetPlatform.android;

    if (!kIsWeb && !isAndroid) {
      throw UnsupportedError(
        'Platform ini belum mendukung Google Sign-In.',
      );
    }

    final redirectUrl = kIsWeb
        ? '${Uri.base.origin}/'
        : 'com.example.pojokkantin://login-callback/';

    return await _client.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: redirectUrl,
      authScreenLaunchMode: kIsWeb
          ? LaunchMode.platformDefault
          : LaunchMode.externalApplication,
      queryParams: {
        'prompt': 'select_account',
      },
    );
  }

  // Mendaftarkan akun menggunakan email dan password.
  static Future<AuthResponse> signUp({
    required String nama,
    required String email,
    required String password,
  }) async {
    return await _client.auth.signUp(
      email: email.trim().toLowerCase(),
      password: password,
      data: {
        'nama': nama.trim(),
      },
    );
  }

  // Mengambil profil pengguna dari database.
  static Future<Map<String, dynamic>>
      getCurrentProfile() async {
    final user = currentUser;

    if (user == null) {
      throw StateError('Pengguna belum login.');
    }

    return await _client
        .from('profiles')
        .select()
        .eq('id', user.id)
        .single();
  }

  // Logout dari Supabase Authentication.
  static Future<void> signOut() async {
    await _client.auth.signOut();
  }
}