import 'package:flutter/material.dart';
import '../core/notifiers/notification_notifier.dart';
import '../core/route_names.dart';
import '../features/notification/notification_page.dart';

class NotificationBell extends StatefulWidget {
  const NotificationBell({super.key, this.onReturn, this.orderOnly = false});
  final bool orderOnly;
  final Future<void> Function()? onReturn;
  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> {
  late final NotificationNotifier _notifier;
  bool _opening = false;
  @override
  void initState() {
    super.initState();
    _notifier = NotificationNotifier(orderOnly: widget.orderOnly);
  }

  @override
  void dispose() {
    _notifier.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    if (_opening) {
      return;
    }
    _opening = true;
    try {
      if (widget.orderOnly) {
        await Navigator.push<void>(
          context,
          MaterialPageRoute(
            builder: (_) => const NotificationPage(orderOnly: true),
          ),
        );
      } else {
        await Navigator.pushNamed(context, AppRoutes.notifications);
      }
      if (!mounted) {
        return;
      }
      await _notifier.refresh();
      if (mounted) {
        await widget.onReturn?.call();
      }
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _notifier,
    builder: (context, _) {
      return IconButton(
        tooltip: _notifier.unread
            ? 'Notifikasi belum dibaca'
            : 'Pusat Notifikasi',
        onPressed: _open,
        icon: Stack(
          clipBehavior: Clip.none,
          children: [
            const Icon(Icons.notifications_none_rounded, size: 26),
            if (_notifier.unread)
              Positioned(
                top: 0,
                right: 0,
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF4545),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.4),
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}
