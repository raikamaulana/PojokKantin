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