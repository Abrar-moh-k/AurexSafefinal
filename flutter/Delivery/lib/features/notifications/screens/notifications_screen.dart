import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../../models/delivery_ops_models.dart';
import '../../../services/delivery_service.dart';

class DeliveryNotificationsScreen extends StatefulWidget {
  const DeliveryNotificationsScreen(
      {super.key, required this.service, this.onOpenReference});

  final DeliveryService service;

  /// Lets the shell jump to the referenced object (delivery, ticket, payout)
  /// instead of showing a dead notification.
  final void Function(String? referenceType, int? referenceId)? onOpenReference;

  @override
  State<DeliveryNotificationsScreen> createState() =>
      _DeliveryNotificationsScreenState();
}

class _DeliveryNotificationsScreenState
    extends State<DeliveryNotificationsScreen> {
  final List<DeliveryNotificationItem> _items = <DeliveryNotificationItem>[];
  bool _loading = true;
  bool _unreadOnly = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await widget.service.notifications(unreadOnly: _unreadOnly);
      if (!mounted) return;
      setState(() {
        _items
          ..clear()
          ..addAll(page.items);
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _markAll() async {
    try {
      await widget.service.markAllNotificationsRead();
      await _load();
    } catch (e) {
      _snack(e.toString());
    }
  }

  Future<void> _open(DeliveryNotificationItem item) async {
    if (!item.isRead) {
      try {
        await widget.service.markNotificationRead(item.id);
        if (mounted) {
          setState(
              () => _items[_items.indexOf(item)] = DeliveryNotificationItem(
                    id: item.id,
                    type: item.type,
                    title: item.title,
                    body: item.body,
                    isRead: true,
                    createdAt: item.createdAt,
                    referenceType: item.referenceType,
                    referenceId: item.referenceId,
                  ));
        }
      } catch (_) {
        // Marking as read must never block opening the destination.
      }
    }
    widget.onOpenReference?.call(item.referenceType, item.referenceId);
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'الإشعارات',
      actions: [
        IconButton(
          tooltip: 'تعليم الكل كمقروء',
          onPressed: _items.any((e) => !e.isRead) ? _markAll : null,
          icon: const Icon(Icons.done_all_rounded),
        ),
      ],
      refresh: _load,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ChoiceChip(
                label: const Text('الكل'),
                selected: !_unreadOnly,
                onSelected: (_) {
                  setState(() => _unreadOnly = false);
                  _load();
                },
              ),
              const SizedBox(width: AppTheme.s8),
              ChoiceChip(
                label: const Text('غير المقروء'),
                selected: _unreadOnly,
                onSelected: (_) {
                  setState(() => _unreadOnly = true);
                  _load();
                },
              ),
            ],
          ),
          const SizedBox(height: AppTheme.s12),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return AppErrorState(message: _error!, onRetry: _load);
    }
    if (_items.isEmpty) {
      return const AppEmptyState(
        icon: Icons.notifications_none_rounded,
        title: 'لا توجد إشعارات',
        message: 'ستظهر هنا تحديثات مهامك ووثائقك وأرباحك أول بأول.',
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: AppTheme.s24),
      itemCount: _items.length,
      separatorBuilder: (_, __) => const SizedBox(height: AppTheme.s8),
      itemBuilder: (context, index) {
        final item = _items[index];
        final accent = _accentFor(item.type);
        return AppCard(
          onTap: () => _open(item),
          color: item.isRead
              ? null
              : AppPalette.surfaceAlt(context)
                  .withOpacity(AppPalette.isDark(context) ? 1 : 0.5),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                    color: accent.withOpacity(0.12), shape: BoxShape.circle),
                child: Icon(_iconFor(item.type), size: 19, color: accent),
              ),
              const SizedBox(width: AppTheme.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.cardTitle.copyWith(
                                color: AppPalette.textPrimary(context)),
                          ),
                        ),
                        if (!item.isRead)
                          Container(
                            width: 8,
                            height: 8,
                            margin: const EdgeInsets.only(right: 6),
                            decoration: BoxDecoration(
                                color: AppPalette.primary(context),
                                shape: BoxShape.circle),
                          ),
                      ],
                    ),
                    if (item.body != null && item.body!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        item.body!,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.secondary
                            .copyWith(color: AppPalette.textMuted(context)),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Text(
                      _relativeTime(item.createdAt),
                      style: AppTheme.caption
                          .copyWith(color: AppPalette.textMuted(context)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  static IconData _iconFor(String type) => switch (type) {
        'document' => Icons.verified_user_outlined,
        'payout' => Icons.account_balance_wallet_outlined,
        'reward' => Icons.card_giftcard_rounded,
        'safety' => Icons.health_and_safety_outlined,
        'support' => Icons.support_agent_rounded,
        'shift' => Icons.schedule_rounded,
        'delivery' => Icons.local_shipping_outlined,
        _ => Icons.notifications_outlined,
      };

  static Color _accentFor(String type) => switch (type) {
        'document' => const Color(0xFF2F6FED),
        'payout' => const Color(0xFF0F8A5F),
        'reward' => const Color(0xFFB26A00),
        'safety' => AppTheme.danger,
        _ => AppTheme.matteCharcoal,
      };

  static String _relativeTime(DateTime? date) {
    if (date == null) return '';
    final diff = DateTime.now().difference(date);
    if (diff.inMinutes < 1) return 'الآن';
    if (diff.inMinutes < 60) return 'قبل ${diff.inMinutes} دقيقة';
    if (diff.inHours < 24) return 'قبل ${diff.inHours} ساعة';
    if (diff.inDays < 7) return 'قبل ${diff.inDays} يوم';
    return '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')}';
  }
}
