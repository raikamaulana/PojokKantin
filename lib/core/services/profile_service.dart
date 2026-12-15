import 'auth_service.dart';
import 'supabase_service.dart';

class ProfileService {
  ProfileService._();

  // Menyimpan data diri pengguna.
  static Future<Map<String, dynamic>> completeProfile({
    required String nama,
    required String username,
    required String nomorHp,
    required String identitas,
  }) async {
    final user = AuthService.currentUser;

    if (user == null) {
      throw StateError('Pengguna belum login.');
    }

    return await SupabaseService.client
        .from('profiles')
        .update({
          'nama': nama.trim(),
          'username': username.trim().toLowerCase(),
          'no_hp': nomorHp.trim(),
          'identitas': identitas.trim().toLowerCase(),
        })
        .eq('id', user.id)
        .select()
        .single();
  }
}