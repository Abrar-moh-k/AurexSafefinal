import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/notifications/push_notification_service.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_async_state.dart';
import '../controllers/notification_controller.dart';
import '../models/notification_model.dart';

/// Inbox with two tabs (all / unread), pull-to-refresh, and real destinations.
///
/// Tapping an item marks it read and then opens the object it belongs to. The
/// previous version pushed the complaint *form* for complaint notifications;
/// it now opens the complaint details screen.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, this.controller});

  final NotificationController? controller;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late final NotificationController _controller;
  late final bool _ownsController;
  StreamSubscription<RemoteMessage>? _pushSubscription;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? NotificationController();
    _ownsController = widget.controller == null;
    WidgetsBinding.instance.addPostFrameCallback((_) => _controller.load());

    // A foreground push means a new row exists on the server: refresh the inbox
    // instead of polling on a timer.
    _pushSubscription = PushNotificationService.instance.onForegroundMessage.listen((_) {
      _controller.refresh();
    });
  }

  @override
  void dispose() {
    _pushSubscription?.cancel();
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final unread = _controller.notifications.where((item) => !item.isRead).toList();
        final all = _controller.notifications;

        return DefaultTabController(
          length: 2,
          child: Scaffold(
            appBar: AppBar(
              title: Text(AppLocalizations.translate('الإشعارات')),
              actions: [
                IconButton(
                  tooltip: AppLocalizations.translate('تحديد الكل كمقروء'),
                  onPressed: _controller.unreadCount == 0 ? null : () => _markAllRead(context),
                  icon: const Icon(Icons.done_all_rounded),
                ),
                PopupMenuButton<String>(
                  tooltip: AppLocalizations.translate('خيارات'),
                  onSelected: (value) {
                    if (value == 'delete-all') _confirmDeleteAll(context);
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: 'delete-all',
                      enabled: _controller.notifications.isNotEmpty,
                      child: Text(AppLocalizations.translate('حذف كل الإشعارات')),
                    ),
                  ],
                ),
              ],
              bottom: TabBar(
                tabs: [
                  Tab(text: AppLocalizations.translate('الكل')),
                  Tab(text: '${AppLocalizations.translate('غير المقروء')} (${_controller.unreadCount})'),
                ],
              ),
            ),
            body: SafeArea(
              child: TabBarView(
                children: [
                  _buildList(context, all, emptyMessage: 'لا توجد إشعارات بعد.'),
                  _buildList(context, unread, emptyMessage: 'لا توجد إشعارات غير مقروءة.'),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildList(BuildContext context, List<NotificationModel> items, {required String emptyMessage}) {
    if (_controller.isLoading && _controller.notifications.isEmpty) {
      return AppLoadingState(message: AppLocalizations.translate('جارٍ تحميل الإشعارات...'));
    }
    if (_controller.status == NotificationStatus.error && _controller.notifications.isEmpty) {
      return AppErrorState(
        message: _controller.errorMessage ?? AppLocalizations.translate('تعذر تحميل الإشعارات.'),
        onRetry: _controller.load,
      );
    }
    if (items.isEmpty) {
      return AppEmptyState(
        message: AppLocalizations.translate(emptyMessage),
        icon: Icons.notifications_none_rounded,
      );
    }

    return RefreshIndicator(
      color: context.appPrimary,
      onRefresh: _controller.refresh,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        itemCount: items.length,
        itemBuilder: (_, index) {
          final item = items[index];
          return _NotificationCard(
            item: item,
            onTap: () => _open(context, item),
            onDelete: () => _delete(context, item),
          );
        },
      ),
    );
  }

  Future<void> _open(BuildContext context, NotificationModel item) async {
    if (!item.isRead) await _controller.markRead(item.id);
    if (!mounted) return;

    final referenceId = item.referenceId;
    final type = item.referenceType ?? item.type;

    if (referenceId == null) {
      // Nothing to open (marketing/announcement notifications).
      return;
    }

    if (type.contains('order')) {
      Navigator.of(context).pushNamed(AppRoutes.orderTracking, arguments: referenceId);
      return;
    }
    if (type.contains('service')) {
      Navigator.of(context).pushNamed(AppRoutes.serviceRequestTracking, arguments: referenceId);
      return;
    }
    if (type.contains('complaint')) {
      Navigator.of(context).pushNamed(AppRoutes.complaintDetails, arguments: referenceId);
      return;
    }
    if (type.contains('chat') || type.contains('message')) {
      Navigator.of(context).pushNamed(
        AppRoutes.chat,
        arguments: {'threadId': referenceId, 'vendorId': 0},
      );
    }
  }

  Future<void> _markAllRead(BuildContext context) async {
    await _controller.markAllRead();
    if (!mounted) return;
    if (_controller.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_controller.errorMessage!, style: const TextStyle(fontFamily: 'Cairo'))),
      );
    }
  }

  Future<void> _delete(BuildContext context, NotificationModel item) async {
    await _controller.delete(item.id);
    if (!mounted) return;
    if (_controller.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_controller.errorMessage!, style: const TextStyle(fontFamily: 'Cairo'))),
      );
    }
  }

  Future<void> _confirmDeleteAll(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppLocalizations.translate('حذف كل الإشعارات')),
        content: Text(AppLocalizations.translate('سيتم حذف جميع الإشعارات من حسابك. هل تريد المتابعة؟')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(AppLocalizations.translate('إلغاء')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: context.appDanger),
            child: Text(AppLocalizations.translate('حذف')),
          ),
        ],
      ),
    );
    if (confirmed == true) await _controller.deleteAll();
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({required this.item, required this.onTap, required this.onDelete});

  final NotificationModel item;
  final VoidCallback onTap;
  final Future<void> Function() onDelete;

  @override
  Widget build(BuildContext context) {
    final accent = _accentColor(context, item.type);
    return Dismissible(
      key: ValueKey(item.id),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) async {
        await onDelete();
        return true;
      },
      background: Container(
        margin: const EdgeInsets.only(bottom: 12),
        alignment: AlignmentDirectional.centerEnd,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: context.appDanger,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
      ),
      child: Card(
        margin: const EdgeInsets.only(bottom: 12),
        color: item.isRead ? context.appSurface : context.appBrandTint,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: item.isRead ? context.appBorder : context.appPrimary.withOpacity(0.35)),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  backgroundColor: accent.withOpacity(0.14),
                  child: Icon(_icon(item.type), color: accent, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              item.title,
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                                color: item.isRead ? context.appTextPrimary : context.appPrimary,
                              ),
                            ),
                          ),
                          if (!item.isRead)
                            Container(
                              width: 8,
                              height: 8,
                              margin: const EdgeInsetsDirectional.only(start: 6, top: 4),
                              decoration: BoxDecoration(color: context.appPrimary, shape: BoxShape.circle),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.body,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12,
                          height: 1.55,
                          color: context.appTextSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _formatDate(item.createdAt),
                        style: TextStyle(fontFamily: 'Cairo', fontSize: 10, color: context.appTextSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

IconData _icon(String type) {
  if (type.contains('order')) return Icons.shopping_bag_outlined;
  if (type.contains('service')) return Icons.handyman_outlined;
  if (type.contains('complaint')) return Icons.report_problem_outlined;
  if (type.contains('offer') || type.contains('marketing')) return Icons.campaign_outlined;
  if (type.contains('chat') || type.contains('message')) return Icons.chat_bubble_outline_rounded;
  if (type.contains('payment')) return Icons.payments_outlined;
  return Icons.notifications_outlined;
}

Color _accentColor(BuildContext context, String type) {
  if (type.contains('order') || type.contains('payment')) return context.appPrimary;
  if (type.contains('complaint')) return context.appDanger;
  if (type.contains('chat') || type.contains('message')) return context.appSuccess;
  if (type.contains('offer')) return AppTheme.warning;
  return context.appPrimary;
}

String _formatDate(DateTime? date) {
  if (date == null) return '';
  final local = date.toLocal();
  return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year} '
      '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}
