import 'package:flutter/material.dart';
import '../../core/app_typography.dart';
import '../../core/models/notification_model.dart';
import '../../core/notifiers/notification_notifier.dart';
import '../../core/route_names.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme.dart';
import '../../shared/app_background.dart';
import '../../shared/app_empty_state.dart';
import '../../shared/app_error_state.dart';
import '../../shared/app_header.dart';
import '../../shared/app_loading.dart';

class NotificationPage extends StatefulWidget {
  const NotificationPage({super.key, this.orderOnly = false});
  final bool orderOnly;
  @override
  State<NotificationPage> createState() => _NotificationPageState();
}

class _NotificationPageState extends State<NotificationPage> {
  late final NotificationNotifier _notifier;
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    _notifier = NotificationNotifier(
      includeList: true,
      orderOnly: widget.orderOnly,
    );
  }

  @override
  void dispose() {
    _notifier.dispose();
    super.dispose();
  }

  Future<void> _act([NotificationModel? item]) async {
    final owner = _notifier.owner;
    if (_busy || owner == null || (item != null && item.recipientId != owner)) {
      return;
    }
    setState(() => _busy = true);
    try {
      if (item == null) {
        await NotificationService.markAllRead(
          owner,
          orderOnly: widget.orderOnly,
        );
      } else if (item.isUnread) {
        await NotificationService.markRead(owner, item.id);
      }
      if (!mounted || AuthService.currentUser?.id != owner) {
        return;
      }
      await _notifier.refresh();
      if (!mounted || AuthService.currentUser?.id != owner || item == null) {
        return;
      }
      // Buka halaman berdasarkan jenis notifikasi.
      final route = switch (item.type) {
        'order_created' => AppRoutes.kantinPesanan,
        'kantin_request_admin' => AppRoutes.adminStatusRequests,
        'kantin_request_owner' => AppRoutes.kantinStatusRequests,
        _ =>
          item.isAdminApplication
              ? AppRoutes.adminPengajuanDetail
              : item.isBuyerOrderEvent
              ? AppRoutes.pesananDetail
              : item.isOwnerEvent
              ? AppRoutes.kantinMenunggu
              : null,
      };
      if (route != null) {
        await Navigator.pushNamed(context, route, arguments: item.referenceId);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Halaman terkait belum tersedia.')),
        );
      }
    } catch (_) {
      if (mounted && AuthService.currentUser?.id == owner) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gagal memperbarui notifikasi. Coba lagi.'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _delete([NotificationModel? item]) async {
    final owner = _notifier.owner;
    if (_busy ||
        owner == null ||
        AuthService.currentUser?.id != owner ||
        (item != null && (item.isUnread || item.recipientId != owner))) {
      return;
    }
    setState(() => _busy = true);
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(
            item == null
                ? 'Hapus notifikasi yang sudah dibaca?'
                : 'Hapus notifikasi ini?',
          ),
          content: Text(
            item == null
                ? (widget.orderOnly
                      ? 'Semua notifikasi pesanan yang sudah dibaca akan dihapus. Notifikasi lain tetap aman.'
                      : 'Semua notifikasi yang sudah dibaca, termasuk yang belum tampil di daftar, akan dihapus permanen. Notifikasi belum dibaca tetap aman.')
                : 'Notifikasi ini akan dihapus permanen. Data pengajuan dan transaksi tidak ikut terhapus.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.error,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Hapus'),
            ),
          ],
        ),
      );
      if (confirmed != true ||
          !mounted ||
          _notifier.owner != owner ||
          AuthService.currentUser?.id != owner) {
        return;
      }
      final count = item == null
          ? await NotificationService.deleteAllRead(
              owner,
              orderOnly: widget.orderOnly,
            )
          : await NotificationService.deleteRead(owner, item.id);
      if (!mounted || AuthService.currentUser?.id != owner) {
        return;
      }
      await _notifier.refresh();
      if (!mounted || AuthService.currentUser?.id != owner) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            count == 0
                ? 'Tidak ada notifikasi yang dapat dihapus.'
                : '$count notifikasi dihapus.',
          ),
        ),
      );
    } catch (_) {
      if (mounted && AuthService.currentUser?.id == owner) {
        await _notifier.refresh();
        if (!mounted || AuthService.currentUser?.id != owner) {
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Penghapusan belum dapat dikonfirmasi. Periksa daftar dan coba lagi.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  String _date(DateTime value) {
    final d = value.toUtc().add(const Duration(hours: 7));
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.day} ${months[d.month - 1]} ${d.year} • ${two(d.hour)}:${two(d.minute)} WIB';
  }

  IconData _icon(NotificationModel n) => switch (n.type) {
    'order_created' => Icons.receipt_long_outlined,
    'order_buyer_processing' => Icons.soup_kitchen_outlined,
    'order_buyer_ready' => Icons.shopping_bag_outlined,
    'order_buyer_paid' => Icons.payments_outlined,
    'order_buyer_completed' => Icons.check_circle_outline,
    'order_buyer_cancelled' => Icons.cancel_outlined,
    'order_buyer_refund_pending' => Icons.schedule_rounded,
    'order_buyer_refunded' => Icons.currency_exchange_rounded,
    'kantin_application_new' ||
    'kantin_application_resubmitted' => Icons.fact_check_outlined,
    'kantin_application_approved' ||
    'kantin_reactivated' => Icons.check_circle_outline,
    'kantin_application_rejected' => Icons.cancel_outlined,
    'kantin_suspended' => Icons.pause_circle_outline,
    'kantin_archived' => Icons.storefront_outlined,
    _ => Icons.notifications_outlined,
  };
  Color _iconColor(NotificationModel n) => switch (n.type) {
    'order_buyer_ready' ||
    'order_buyer_paid' ||
    'order_buyer_completed' ||
    'order_buyer_refunded' => AppTheme.success,
    'order_buyer_cancelled' => AppTheme.error,
    'order_buyer_refund_pending' => const Color(0xFF946217),
    _ => AppTheme.primary,
  };

  Color _iconBackground(NotificationModel n) => switch (n.type) {
    'order_buyer_ready' ||
    'order_buyer_paid' ||
    'order_buyer_completed' ||
    'order_buyer_refunded' => AppTheme.sage,
    'order_buyer_refund_pending' => AppTheme.warmSand,
    'order_buyer_cancelled' => AppTheme.softBlush,
    _ => AppTheme.tint,
  };

  Widget _tile(NotificationModel n) => Card(
    margin: const EdgeInsets.only(bottom: 10),
    elevation: 0,
    color: n.isUnread ? AppTheme.softBlush : Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: AppTheme.divider),
    ),
    clipBehavior: Clip.antiAlias,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: InkWell(
            onTap: _busy ? null : () => _act(n),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: _iconBackground(n),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(_icon(n), color: _iconColor(n)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(n.title, style: AppTypography.cardTitle),
                        const SizedBox(height: 4),
                        Text(n.message, style: AppTypography.description),
                        const SizedBox(height: 8),
                        Text(
                          _date(n.createdAt),
                          style: AppTypography.caption.copyWith(
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (n.isUnread) ...[
                    const SizedBox(width: 6),
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: AppTheme.accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        if (!n.isUnread)
          Padding(
            padding: const EdgeInsets.only(top: 4, right: 4),
            child: IconButton(
              tooltip: 'Hapus notifikasi',
              color: AppTheme.error,
              onPressed: _busy ? null : () => _delete(n),
              icon: const Icon(Icons.delete_outline_rounded),
            ),
          ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _notifier,
    builder: (context, _) {
      final valid =
          _notifier.owner != null &&
          _notifier.owner == AuthService.currentUser?.id;
      return Scaffold(
        appBar: AppHeader(
          title: const Text('Pusat Notifikasi'),
          actions: [
            PopupMenuButton<String>(
              tooltip: 'Kelola notifikasi',
              enabled: valid && !_busy,
              onSelected: (action) {
                if (action == 'refresh') {
                  _notifier.refresh();
                } else if (action == 'delete') {
                  _delete();
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'refresh',
                  child: Text('Muat ulang'),
                ),
                PopupMenuItem(
                  value: 'delete',
                  enabled:
                      _notifier.loaded &&
                      (_notifier.items.any((n) => !n.isUnread) ||
                          _notifier.hasMore),
                  child: const Text('Hapus yang Sudah Dibaca'),
                ),
              ],
            ),
          ],
        ),
        body: AppBackground(
          variant: AppBackgroundVariant.abstractOverlay,
          overlayOpacity: 0.10,
          child: SafeArea(
            child: !valid
                ? const Center(child: Text('Sesi pengguna tidak tersedia.'))
                : !_notifier.loaded && _notifier.loading
                ? const AppLoading(message: 'Memuat notifikasi...')
                : !_notifier.loaded
                ? Center(
                    child: SingleChildScrollView(
                      child: AppErrorState(
                        message:
                            _notifier.error ?? 'Notifikasi belum tersedia.',
                        onRetry: _notifier.refresh,
                      ),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _notifier.refresh,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(20),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 720),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 8,
                                children: [
                                  Text(
                                    'Notifikasi',
                                    style: AppTypography.sectionTitle,
                                  ),
                                  TextButton(
                                    onPressed: _busy || !_notifier.unread
                                        ? null
                                        : () => _act(),
                                    child: const Text('Baca Semua'),
                                  ),
                                ],
                              ),
                              Text(
                                _notifier.unread
                                    ? 'Ada notifikasi belum dibaca.'
                                    : 'Tidak ada notifikasi belum dibaca.',
                                style: AppTypography.caption,
                              ),
                              const SizedBox(height: 12),
                              if (_notifier.loading || _busy)
                                const LinearProgressIndicator(),
                              if (_notifier.error != null)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                  ),
                                  child: Text(
                                    _notifier.error!,
                                    style: const TextStyle(
                                      color: AppTheme.error,
                                    ),
                                  ),
                                ),
                              if (_notifier.items.isEmpty)
                                const AppEmptyState(
                                  icon: Icons.notifications_none_rounded,
                                  title: 'Belum Ada Notifikasi',
                                  description:
                                      'Informasi terbaru mengenai aktivitas akunmu akan muncul di sini.',
                                )
                              else
                                ..._notifier.items.map(_tile),
                              if (_notifier.hasMore)
                                OutlinedButton(
                                  onPressed: _busy || _notifier.loading
                                      ? null
                                      : _notifier.loadMore,
                                  child: const Text('Muat Lebih Banyak'),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
        ),
      );
    },
  );
}
