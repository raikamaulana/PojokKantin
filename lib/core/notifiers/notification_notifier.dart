import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/notification_model.dart';
import '../services/auth_service.dart';
import '../services/notification_service.dart';
import '../services/supabase_service.dart';

// Each mounted bell/inbox owns its subscription. RLS remains authoritative.
class NotificationNotifier extends ChangeNotifier with WidgetsBindingObserver {
  NotificationNotifier({this.includeList = false, this.orderOnly = false}) {
    WidgetsBinding.instance.addObserver(this);
    _auth = AuthService.authStateChanges.listen(
      (_) => _syncAccount(),
      onError: (Object _) {},
    );
    _syncAccount();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      final state = WidgetsBinding.instance.lifecycleState;
      if (state == null || state == AppLifecycleState.resumed) {
        _syncAccount();
      }
    });
  }
  final bool includeList, orderOnly;
  static int _sequence = 0;
  StreamSubscription<AuthState>? _auth;
  RealtimeChannel? _channel;
  Timer? _timer;
  String? _owner;
  int _generation = 0;
  int _limit = 50;
  bool _disposed = false;
  bool _running = false;
  bool _pending = false;
  List<NotificationModel> items = const [];
  bool unread = false;
  bool loading = true;
  bool loaded = false;
  bool hasMore = false;
  String? error;
  String? get owner => _owner;

  Future<void> _remove(RealtimeChannel channel) async {
    try {
      await SupabaseService.client.removeChannel(channel);
    } catch (_) {
      /* best effort */
    }
  }

  void _syncAccount() {
    if (_disposed) {
      return;
    }
    final id = AuthService.currentUser?.id;
    if (id != _owner) {
      _generation++;
      _owner = id;
      final old = _channel;
      _channel = null;
      if (old != null) {
        unawaited(_remove(old));
      }
      items = const [];
      unread = false;
      loaded = false;
      loading = id != null;
      hasMore = false;
      error = null;
      _limit = 50;
      notifyListeners();
      if (id != null) {
        final generation = _generation;
        try {
          final channel = SupabaseService.client.channel(
            'notifications:$id:${++_sequence}',
          );
          _channel = channel;
          channel
              .onPostgresChanges(
                event: PostgresChangeEvent.all,
                schema: 'public',
                table: 'notifications',
                filter: PostgresChangeFilter(
                  type: PostgresChangeFilterType.eq,
                  column: 'recipient_id',
                  value: id,
                ),
                callback: (_) {
                  if (!_disposed && generation == _generation) {
                    unawaited(refresh());
                  }
                },
              )
              .subscribe((status, [error]) {
                if (!_disposed &&
                    generation == _generation &&
                    status == RealtimeSubscribeStatus.subscribed) {
                  unawaited(refresh());
                }
              });
        } catch (_) {
          /* polling still works */
        }
      }
    }
    if (id == null) {
      loading = false;
      return;
    }
    unawaited(refresh());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncAccount();
    }
  }

  Future<void> refresh() async {
    if (_disposed || _owner == null) {
      return;
    }
    if (_running) {
      _pending = true;
      return;
    }
    _running = true;
    try {
      do {
        _pending = false;
        final id = _owner;
        if (_disposed || id == null) {
          break;
        }
        final generation = _generation;
        loading = true;
        notifyListeners();
        try {
          final rows = includeList
              ? await NotificationService.getNotifications(
                  id,
                  limit: _limit + 1,
                  orderOnly: orderOnly,
                )
              : <NotificationModel>[];
          final hasUnread = await NotificationService.hasUnread(
            id,
            orderOnly: orderOnly,
          );
          if (_disposed ||
              generation != _generation ||
              AuthService.currentUser?.id != id) {
            continue;
          }
          hasMore = includeList && rows.length > _limit;
          items = List.unmodifiable(rows.take(_limit));
          unread = hasUnread;
          loaded = true;
          error = null;
        } catch (_) {
          if (!_disposed && generation == _generation) {
            error = 'Gagal memuat notifikasi. Periksa koneksi internet.';
          }
        } finally {
          if (!_disposed && generation == _generation) {
            loading = false;
            notifyListeners();
          }
        }
      } while (_pending && !_disposed);
    } finally {
      _running = false;
    }
  }

  Future<void> loadMore() async {
    if (loading || !hasMore) {
      return;
    }
    _limit += 50;
    await refresh();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _auth?.cancel();
    final channel = _channel;
    if (channel != null) {
      unawaited(_remove(channel));
    }
    super.dispose();
  }
}
