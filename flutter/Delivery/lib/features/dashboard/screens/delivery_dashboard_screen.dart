import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_responsive.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_async_state.dart';
import '../../../core/widgets/aurex_section_card.dart';
import '../../../core/widgets/delivery_status_badge.dart';
import '../../../models/delivery_model.dart';
import '../../../services/delivery_service.dart';
import '../../chatbot/delivery_chatbot_screen.dart';
import '../../deliveries/screens/delivery_details_screen.dart';
import '../../deliveries/screens/delivery_history_screen.dart';
import '../../documents/screens/documents_screen.dart';
import '../../notifications/screens/notifications_screen.dart';
import '../../performance/screens/performance_screen.dart';
import '../../rewards/screens/rewards_screen.dart';
import '../../safety/screens/safety_center_screen.dart';
import '../../settings/screens/delivery_settings_screen.dart';
import '../../shifts/screens/shifts_screen.dart';
import '../../support/screens/support_center_screen.dart';
import '../../tracking/screens/delivery_map_screen.dart';
import '../../wallet/screens/wallet_screen.dart';

class DeliveryDashboardScreen extends StatefulWidget {
  const DeliveryDashboardScreen({
    super.key,
    required this.service,
    required this.onLoggedOut,
    this.onSwitchTab,
    this.onUnreadChanged,
    this.onOpenNotificationRef,
  });

  final DeliveryService service;
  final VoidCallback onLoggedOut;
  final ValueChanged<int>? onSwitchTab;
  final ValueChanged<int>? onUnreadChanged;
  final void Function(String? refType, int? refId)? onOpenNotificationRef;

  @override
  State<DeliveryDashboardScreen> createState() =>
      _DeliveryDashboardScreenState();
}

class _DeliveryDashboardScreenState extends State<DeliveryDashboardScreen> {
  DeliveryDashboard? _dashboard;
  DeliveryDriverProfile? _profile;
  bool _loading = true;
  bool _togglingShift = false;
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
      final results = await Future.wait([
        widget.service.dashboard(),
        widget.service.me(),
      ]);
      if (!mounted) return;
      final dash = results[0] as DeliveryDashboard;
      final profile = results[1] as DeliveryDriverProfile;
      setState(() {
        _dashboard = dash;
        _profile = profile;
      });
      widget.onUnreadChanged?.call(dash.unreadNotifications);
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleAvailability(bool next) async {
    if (_togglingShift) return;
    setState(() => _togglingShift = true);
    try {
      await widget.service.updateAvailability(next);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next
                ? 'أنت الآن متاح لاستقبال طلبات التوصيل.'
                : 'تم إيقاف استقبال الطلبات مؤقتًا.'),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          action: msg.contains('وثائق') || msg.contains('وثيقة')
              ? SnackBarAction(
                  label: 'مركز الوثائق',
                  onPressed: () =>
                      _push(DeliveryDocumentsScreen(service: widget.service)),
                )
              : null,
        ),
      );
    } finally {
      if (mounted) setState(() => _togglingShift = false);
    }
  }

  Future<void> _push(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final dash = _dashboard;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('لوحة المندوب',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            if (_profile != null)
              Text(
                'مرحبًا، ${_profile!.name}',
                style: TextStyle(
                    fontSize: 12, color: AppColors.pureWhite.withOpacity(0.78)),
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'المساعد الذكي',
            onPressed: () =>
                _push(DeliveryChatbotScreen(service: widget.service)),
            icon: const Icon(Icons.smart_toy_outlined),
          ),
          IconButton(
            tooltip: 'الإشعارات',
            onPressed: () => _push(
              DeliveryNotificationsScreen(
                service: widget.service,
                onOpenReference: (type, id) {
                  if (widget.onOpenNotificationRef != null) {
                    widget.onOpenNotificationRef!(type, id);
                  } else if (type == 'delivery' && id != null) {
                    _push(DeliveryDetailsScreen(
                        service: widget.service, deliveryId: id));
                  }
                },
              ),
            ),
            icon: Badge(
              isLabelVisible: (dash?.unreadNotifications ?? 0) > 0,
              label: Text('${dash?.unreadNotifications ?? 0}'),
              child: const Icon(Icons.notifications_outlined),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const AppLoadingState(message: 'جارٍ تحميل بيانات المندوب...')
            : _error != null && dash == null
                ? AppErrorState(message: _error!, onRetry: _load)
                : RefreshIndicator(
                    onRefresh: _load,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: ResponsiveContent(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // 1. Hero availability & earnings header
                            Container(
                              padding: const EdgeInsets.all(AppSpacing.lg),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topRight,
                                  end: Alignment.bottomLeft,
                                  colors: [tokens.heroStart, tokens.heroEnd],
                                ),
                                borderRadius: BorderRadius.circular(22),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Container(
                                                  width: 10,
                                                  height: 10,
                                                  decoration: BoxDecoration(
                                                    shape: BoxShape.circle,
                                                    color: dash!.isAvailable
                                                        ? AppColors.mintGreen
                                                        : AppColors.softLilac
                                                            .withOpacity(0.45),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Flexible(
                                                  child: Text(
                                                    dash.isAvailable
                                                        ? 'متصل وجاهز للتوصيل'
                                                        : 'غير متصل حاليًا',
                                                    style: const TextStyle(
                                                      color:
                                                          AppColors.pureWhite,
                                                      fontSize: 15,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              dash.activeShiftTitle ??
                                                  (dash.hasActiveShift
                                                      ? 'مناوبة نشطة قيد التشغيل'
                                                      : 'لا توجد مناوبة مجدولة حاليًا'),
                                              style: TextStyle(
                                                color: AppColors.pureWhite
                                                    .withOpacity(0.75),
                                                fontSize: 12.5,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Switch.adaptive(
                                        value: dash.isAvailable,
                                        activeColor: AppColors.matteCharcoal,
                                        activeTrackColor: AppColors.mintGreen,
                                        onChanged: _togglingShift
                                            ? null
                                            : _toggleAvailability,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: AppSpacing.md),
                                  Container(
                                    padding:
                                        const EdgeInsets.all(AppSpacing.md),
                                    decoration: BoxDecoration(
                                      color:
                                          AppColors.pureWhite.withOpacity(0.08),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                          color: AppColors.pureWhite
                                              .withOpacity(0.12)),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: _HeroStat(
                                            label: 'أرباح اليوم',
                                            value:
                                                '${dash.todayEarnings.toStringAsFixed(2)} ر.س',
                                            accent: AppColors.mintGreen,
                                          ),
                                        ),
                                        Container(
                                          width: 1,
                                          height: 36,
                                          color: AppColors.pureWhite
                                              .withOpacity(0.16),
                                        ),
                                        Expanded(
                                          child: _HeroStat(
                                            label: 'الرصيد المتاح',
                                            value:
                                                '${dash.availableBalance.toStringAsFixed(2)} ر.س',
                                            accent: AppColors.softLilac,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // 2. Document compliance alert if needed
                            if (!dash.documentsApproved) ...[
                              const SizedBox(height: AppSpacing.md),
                              Card(
                                color: tokens.warningSurface,
                                child: ListTile(
                                  leading: Icon(Icons.warning_amber_rounded,
                                      color: tokens.warning),
                                  title: Text(
                                    'مطلوب استكمال أو تجديد الوثائق',
                                    style: TextStyle(
                                        color: tokens.warning,
                                        fontWeight: FontWeight.w700),
                                  ),
                                  subtitle: Text(
                                    dash.documentsMessage ??
                                        'ارفع وثائقك المعتمدة في مركز الوثائق لتفعيل المناوبة.',
                                    style: TextStyle(color: tokens.warning),
                                  ),
                                  trailing:
                                      const Icon(Icons.chevron_left_rounded),
                                  onTap: () => _push(DeliveryDocumentsScreen(
                                      service: widget.service)),
                                ),
                              ),
                            ],

                            // 3. Active delivery spotlight
                            if (dash.currentTask != null) ...[
                              const SizedBox(height: AppSpacing.md),
                              _ActiveDeliveryCard(
                                delivery: dash.currentTask!,
                                onDetails: () => _push(
                                  DeliveryDetailsScreen(
                                      service: widget.service,
                                      deliveryId: dash.currentTask!.id),
                                ),
                                onMap: () => _push(
                                  DeliveryMapScreen(
                                    service: widget.service,
                                    delivery: dash.currentTask!,
                                  ),
                                ),
                              ),
                            ],

                            // 4. Responsive KPI Grid
                            const SizedBox(height: AppSpacing.md),
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final cols = AppResponsive.gridColumns(context,
                                    compact: 2, tablet: 4);
                                final items = [
                                  AurexKpiTile(
                                    label: 'المهام النشطة',
                                    value: '${dash.assigned}',
                                    icon: Icons.assignment_turned_in_outlined,
                                    tintColor: tokens.info,
                                    tintSurface: tokens.infoSurface,
                                    onTap: () => widget.onSwitchTab?.call(1),
                                  ),
                                  AurexKpiTile(
                                    label: 'المكتملة',
                                    value: '${dash.completed}',
                                    icon: Icons.check_circle_outline_rounded,
                                    tintColor: tokens.success,
                                    tintSurface: tokens.successSurface,
                                    onTap: () => _push(DeliveryHistoryScreen(
                                        service: widget.service)),
                                  ),
                                  AurexKpiTile(
                                    label: 'التقييم العام',
                                    value: dash.ratingsCount > 0
                                        ? '${dash.ratingAverage.toStringAsFixed(1)} ★'
                                        : 'جديد',
                                    icon: Icons.star_outline_rounded,
                                    tintColor: tokens.warning,
                                    tintSurface: tokens.warningSurface,
                                    onTap: () => _push(
                                        DeliveryPerformanceScreen(
                                            service: widget.service)),
                                  ),
                                  AurexKpiTile(
                                    label: 'الالتزام بالوقت',
                                    value:
                                        '${dash.onTimeRate.toStringAsFixed(0)}%',
                                    icon: Icons.speed_rounded,
                                    tintColor: tokens.accentChipFg,
                                    tintSurface: tokens.accentChipBg,
                                    onTap: () => _push(
                                        DeliveryPerformanceScreen(
                                            service: widget.service)),
                                  ),
                                ];
                                return GridView.builder(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  itemCount: items.length,
                                  gridDelegate:
                                      SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: cols,
                                    crossAxisSpacing: AppSpacing.sm,
                                    mainAxisSpacing: AppSpacing.sm,
                                    mainAxisExtent: 126,
                                  ),
                                  itemBuilder: (_, i) => items[i],
                                );
                              },
                            ),

                            // 5. Quick Access to ALL Extended Modules
                            const SizedBox(height: AppSpacing.md),
                            AurexSectionCard(
                              title: 'العمليات والخدمات الميدانية',
                              subtitle:
                                  'وصول مباشر لجميع وحدات المندوب المرتبطة بالخادم',
                              child: LayoutBuilder(
                                builder: (context, _) {
                                  final cols = AppResponsive.isCompact(context)
                                      ? 2
                                      : (AppResponsive.isTablet(context)
                                          ? 4
                                          : 3);
                                  final shortcuts = <({
                                    String title,
                                    IconData icon,
                                    VoidCallback onTap
                                  })>[
                                    (
                                      title: 'المناوبات',
                                      icon: Icons.schedule_rounded,
                                      onTap: () => _push(DeliveryShiftsScreen(
                                          service: widget.service)),
                                    ),
                                    (
                                      title: 'المحفظة والسحب',
                                      icon:
                                          Icons.account_balance_wallet_outlined,
                                      onTap: () => _push(DeliveryWalletScreen(
                                          service: widget.service)),
                                    ),
                                    (
                                      title: 'سجل التوصيلات',
                                      icon: Icons.history_rounded,
                                      onTap: () => _push(DeliveryHistoryScreen(
                                          service: widget.service)),
                                    ),
                                    (
                                      title: 'الوثائق',
                                      icon: Icons.badge_outlined,
                                      onTap: () => _push(
                                          DeliveryDocumentsScreen(
                                              service: widget.service)),
                                    ),
                                    (
                                      title: 'الأداء والتقييمات',
                                      icon: Icons.insights_rounded,
                                      onTap: () => _push(
                                          DeliveryPerformanceScreen(
                                              service: widget.service)),
                                    ),
                                    (
                                      title: 'المكافآت',
                                      icon: Icons.emoji_events_outlined,
                                      onTap: () => _push(DeliveryRewardsScreen(
                                          service: widget.service)),
                                    ),
                                    (
                                      title: 'الدعم والشكاوى',
                                      icon: Icons.support_agent_rounded,
                                      onTap: () => _push(
                                          DeliverySupportCenterScreen(
                                              service: widget.service)),
                                    ),
                                    (
                                      title: 'مركز السلامة',
                                      icon: Icons.health_and_safety_outlined,
                                      onTap: () => _push(
                                            DeliverySafetyCenterScreen(
                                              service: widget.service,
                                              activeDeliveryId:
                                                  dash.currentTask?.id,
                                            ),
                                          ),
                                    ),
                                    (
                                      title: 'الإعدادات',
                                      icon: Icons.tune_rounded,
                                      onTap: () => _push(
                                            DeliverySettingsScreen(
                                              service: widget.service,
                                              onLoggedOut: widget.onLoggedOut,
                                            ),
                                          ),
                                    ),
                                  ];

                                  return GridView.builder(
                                    shrinkWrap: true,
                                    physics:
                                        const NeverScrollableScrollPhysics(),
                                    itemCount: shortcuts.length,
                                    gridDelegate:
                                        SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: cols,
                                      crossAxisSpacing: AppSpacing.xs,
                                      mainAxisSpacing: AppSpacing.xs,
                                      mainAxisExtent: 86,
                                    ),
                                    itemBuilder: (_, idx) {
                                      final item = shortcuts[idx];
                                      return InkWell(
                                        borderRadius: BorderRadius.circular(14),
                                        onTap: item.onTap,
                                        child: Container(
                                          padding: const EdgeInsets.all(
                                              AppSpacing.xs),
                                          decoration: BoxDecoration(
                                            color: tokens.surfaceSubtle,
                                            borderRadius:
                                                BorderRadius.circular(14),
                                          ),
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Icon(item.icon, size: 22),
                                              const SizedBox(height: 6),
                                              Text(
                                                item.title,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                textAlign: TextAlign.center,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .labelSmall,
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                          ],
                        ),
                      ),
                    ),
                  ),
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat(
      {required this.label, required this.value, required this.accent});

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
                color: AppColors.pureWhite.withOpacity(0.72), fontSize: 12),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              value,
              style: TextStyle(
                  color: accent, fontSize: 17, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActiveDeliveryCard extends StatelessWidget {
  const _ActiveDeliveryCard({
    required this.delivery,
    required this.onDetails,
    required this.onMap,
  });

  final DeliveryModel delivery;
  final VoidCallback onDetails;
  final VoidCallback onMap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return AurexSectionCard(
      title: 'مهمة التوصيل الحالية',
      subtitle: 'طلب ${delivery.orderNumber} • ${delivery.customerName}',
      trailing: DeliveryStatusBadge(status: delivery.status, compact: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (delivery.deliveryAddress != null)
            Row(
              children: [
                Icon(Icons.location_on_outlined, size: 18, color: tokens.info),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    delivery.deliveryAddress!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: onDetails,
                  icon: const Icon(Icons.open_in_new_rounded, size: 18),
                  label: const Text('متابعة المهمة'),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              OutlinedButton.icon(
                onPressed: onMap,
                icon: const Icon(Icons.map_outlined, size: 18),
                label: const Text('الخريطة'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
