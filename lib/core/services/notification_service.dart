import '../models/notification_model.dart';
import 'auth_service.dart';
import 'supabase_service.dart';

class NotificationService {
  NotificationService._();
  static void checkSession(String owner) {
    if (AuthService.currentUser?.id != owner) {
      throw StateError('Sesi pengguna berubah.');
    }
  }

  static Future<List<NotificationModel>> getNotifications(
    String owner, {
    int limit = 50,
  }) async {
    checkSession(owner);
    final rows = await SupabaseService.client
        .from('notifications')
        .select(
          'id,recipient_id,type,title,message,reference_id,created_at,read_at',
        )
        .eq('recipient_id', owner)
        .order('created_at', ascending: false)
        .order('id', ascending: false)
        .limit(limit);
    checkSession(owner);
    return rows.map(NotificationModel.fromJson).toList();
  }

  static Future<bool> hasUnread(String owner) async {
    checkSession(owner);
    final rows = await SupabaseService.client
        .from('notifications')
        .select('id')
        .eq('recipient_id', owner)
        .isFilter('read_at', null)
        .limit(1);
    checkSession(owner);
    return rows.isNotEmpty;
  }

  static Future<void> markRead(String owner, String id) async {
    checkSession(owner);
    await SupabaseService.client.rpc(
      'mark_notification_read',
      params: {'p_notification_id': id},
    );
    checkSession(owner);
  }

  static Future<void> markAllRead(String owner) async {
    checkSession(owner);
    await SupabaseService.client.rpc('mark_all_notifications_read');
    checkSession(owner);
  }

  static Future<int> deleteRead(String owner, String id) async {
    checkSession(owner);
    final count = await SupabaseService.client.rpc(
      'delete_notification',
      params: {'p_notification_id': id},
    );
    checkSession(owner);
    return count as int;
  }

  static Future<int> deleteAllRead(String owner) async {
    checkSession(owner);
    final count = await SupabaseService.client.rpc('delete_read_notifications');
    checkSession(owner);
    return count as int;
  }
}
