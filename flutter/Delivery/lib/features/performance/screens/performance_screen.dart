import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../../models/delivery_ops_models.dart';
import '../../../services/delivery_service.dart';

/// Ratings, KPIs and reward campaigns — all computed server-side from real
/// deliveries, never from client-side counters.
class DeliveryPerformanceScreen extends StatefulWidget {
  const DeliveryPerformanceScreen({super.key, required this.service});

  final DeliveryService service;

  @override
  State<DeliveryPerformanceScreen> createState() =>
      _DeliveryPerformanceScreenState();
}

class _DeliveryPerformanceScreenState extends State<DeliveryPerformanceScreen> {
  DeliveryPerformance? _performance;
  DeliveryRatingsPage? _ratings;
  DeliveryRewardsSummary? _rewards;
  bool _loading = true;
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
      final results = await Future.wait(<Future<dynamic>>[
        widget.service.performance(),
        widget.service.ratings(),
        widget.service.rewards(),
      ]);
      if (!mounted) return;
      setState(() {
        _performance = results[0] as DeliveryPerformance;
        _ratings = results[1] as DeliveryRatingsPage;
        _rewards = results[2] as DeliveryRewardsSummary;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'الأداء والتقييم',
      refresh: _load,
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? AppErrorState(message: _error!, onRetry: _load)
              : ListView(
                  children: [
                    _kpiGrid(),
                    const SizedBox(height: AppTheme.s24),
                    SectionHeader(
                      title: 'المكافآت النشطة',
                      subtitle: _rewards?.totalEarned != null
                          ? 'إجمالي المكافآت المكتسبة: ${_rewards!.totalEarned.toStringAsFixed(2)} ريال'
                          : null,
                    ),
                    if (_rewards == null || _rewards!.active.isEmpty)
                      AppCard(
                        child: Text(
                          'لا توجد حملات مكافآت نشطة حاليًا. ستظهر هنا حملات الإدارة تلقائيًا.',
                          style: AppTheme.secondary
                              .copyWith(color: AppPalette.textMuted(context)),
                        ),
                      )
                    else
                      ..._rewards!.active.map(
                        (reward) => Padding(
                          padding: const EdgeInsets.only(bottom: AppTheme.s8),
                          child: AppCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        reward.title,
                                        style: AppTheme.cardTitle.copyWith(
                                            color: AppPalette.textPrimary(
                                                context)),
                                      ),
                                    ),
                                    Text(
                                      '${reward.amount.toStringAsFixed(0)} ريال',
                                      style: AppTheme.cardTitle.copyWith(
                                          color: AppPalette.primary(context)),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppTheme.s8),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(999),
                                  child: LinearProgressIndicator(
                                    value: (reward.progressPercent / 100)
                                        .clamp(0, 1),
                                    minHeight: 8,
                                    backgroundColor:
                                        AppPalette.surfaceAlt(context),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${reward.progress.toStringAsFixed(0)} من ${reward.target.toStringAsFixed(0)} (${reward.progressPercent.toStringAsFixed(0)}%)',
                                  style: AppTheme.caption.copyWith(
                                      color: AppPalette.textMuted(context)),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: AppTheme.s24),
                    SectionHeader(
                      title: 'تقييمات العملاء',
                      subtitle: _ratings?.average != null
                          ? 'المتوسط ${_ratings!.average!.toStringAsFixed(2)} من ${_ratings!.total} تقييم'
                          : 'لم يصلك تقييم بعد',
                    ),
                    if (_ratings == null || _ratings!.items.isEmpty)
                      AppCard(
                        child: Text(
                          'تُجمع التقييمات من العملاء بعد كل تسليم مكتمل.',
                          style: AppTheme.secondary
                              .copyWith(color: AppPalette.textMuted(context)),
                        ),
                      )
                    else
                      ..._ratings!.items.map(
                        (rating) => Padding(
                          padding: const EdgeInsets.only(bottom: AppTheme.s8),
                          child: AppCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: List.generate(
                                    5,
                                    (index) => Icon(
                                      index < rating.rating
                                          ? Icons.star_rounded
                                          : Icons.star_outline_rounded,
                                      size: 16,
                                      color: const Color(0xFFF2A93B),
                                    ),
                                  ),
                                ),
                                if (rating.comment?.isNotEmpty == true) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    rating.comment!,
                                    style: AppTheme.body.copyWith(
                                        color: AppPalette.textPrimary(context)),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
    );
  }

  Widget _kpiGrid() {
    final performance = _performance;
    if (performance == null) return const SizedBox.shrink();

    final items = <(String, String, IconData)>[
      (
        '${performance.delivered}',
        'توصيلات مكتملة',
        Icons.check_circle_outline_rounded
      ),
      (
        performance.successRate == null
            ? '—'
            : '${performance.successRate!.toStringAsFixed(1)}%',
        'نسبة النجاح',
        Icons.trending_up_rounded,
      ),
      (
        performance.onTimeRate == null
            ? '—'
            : '${performance.onTimeRate!.toStringAsFixed(1)}%',
        'الالتزام بالوقت',
        Icons.timer_outlined,
      ),
      (
        performance.ratingAverage == null
            ? '—'
            : performance.ratingAverage!.toStringAsFixed(2),
        'متوسط التقييم',
        Icons.star_outline_rounded,
      ),
      (
        '${performance.rewardsWon}',
        'مكافآت مكتسبة',
        Icons.card_giftcard_outlined
      ),
      (
        '${performance.streakDays}',
        'أيام متتالية',
        Icons.local_fire_department_outlined
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 520 ? 3 : 2;
        const spacing = AppTheme.s12;
        final width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: items
              .map(
                (item) => SizedBox(
                  width: width,
                  child: AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(item.$3,
                            size: 18, color: AppPalette.primary(context)),
                        const SizedBox(height: AppTheme.s8),
                        Text(
                          item.$1,
                          style: AppTheme.screenTitle.copyWith(
                              color: AppPalette.textPrimary(context),
                              fontSize: 22),
                        ),
                        Text(
                          item.$2,
                          style: AppTheme.caption
                              .copyWith(color: AppPalette.textMuted(context)),
                        ),
                      ],
                    ),
                  ),
                ),
              )
              .toList(),
        );
      },
    );
  }
}
