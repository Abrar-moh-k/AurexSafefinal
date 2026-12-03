import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_responsive.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_async_state.dart';
import '../../../core/widgets/aurex_section_card.dart';
import '../../../models/delivery_ops_models.dart';
import '../../../services/delivery_service.dart';

class DeliveryRewardsScreen extends StatefulWidget {
  const DeliveryRewardsScreen({super.key, required this.service});

  final DeliveryService service;

  @override
  State<DeliveryRewardsScreen> createState() => _DeliveryRewardsScreenState();
}

class _DeliveryRewardsScreenState extends State<DeliveryRewardsScreen> {
  DeliveryRewardsSummary? _summary;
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
      final data = await widget.service.rewards();
      if (mounted) setState(() => _summary = data);
    } catch (e) {
      if (mounted)
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final summary = _summary;

    return Scaffold(
      appBar: AppBar(title: const Text('المكافآت والحوافز')),
      body: SafeArea(
        child: _loading
            ? const AppLoadingState(message: 'جارٍ تحميل مكافآتك...')
            : _error != null && summary == null
                ? AppErrorState(message: _error!, onRetry: _load)
                : RefreshIndicator(
                    onRefresh: _load,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: ResponsiveContent(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Tier Banner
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
                                      Container(
                                        width: 52,
                                        height: 52,
                                        decoration: BoxDecoration(
                                          color: AppColors.softLilac,
                                          borderRadius:
                                              BorderRadius.circular(16),
                                        ),
                                        child: const Icon(
                                          Icons.emoji_events_rounded,
                                          color: AppColors.matteCharcoal,
                                          size: 28,
                                        ),
                                      ),
                                      const SizedBox(width: AppSpacing.sm),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              summary!.tierLabel == null
                                                  ? 'النقاط والمستويات غير متاحة حالياً'
                                                  : 'المستوى الحالي: ${summary.tierLabel}',
                                              style: const TextStyle(
                                                color: AppColors.pureWhite,
                                                fontSize: 18,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                            Text(
                                              '${summary.points == null ? '' : '${summary.points} نقطة • '}حوافز الحملات المكتسبة: ${summary.totalEarned.toStringAsFixed(2)} ر.س',
                                              style: TextStyle(
                                                color: AppColors.pureWhite
                                                    .withOpacity(0.8),
                                                fontSize: 12.5,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (summary.nextTier != null &&
                                      summary.nextTierPoints != null) ...[
                                    const SizedBox(height: AppSpacing.md),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(
                                          AppSpacing.pillRadius),
                                      child: LinearProgressIndicator(
                                        value: (summary.progressPercent / 100)
                                            .clamp(0.0, 1.0),
                                        minHeight: 8,
                                        backgroundColor: AppColors.pureWhite
                                            .withOpacity(0.16),
                                        color: AppColors.mintGreen,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'التقدم نحو المستوى التالي (${summary.nextTierPoints} نقطة): ${summary.progressPercent}%',
                                      style: TextStyle(
                                        color: AppColors.pureWhite
                                            .withOpacity(0.78),
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),

                            // Campaigns from the actual API, not synthetic points.
                            if (summary.active.isNotEmpty) ...[
                              AurexSectionCard(
                                title: 'حملات المكافآت النشطة',
                                child: Column(
                                  children: summary.active
                                      .map((item) => ListTile(
                                            contentPadding: EdgeInsets.zero,
                                            title: Text(item.title),
                                            subtitle: Text(
                                                'التقدم ${item.progress.toStringAsFixed(0)} / ${item.target.toStringAsFixed(0)}'),
                                            trailing: Text(
                                                '${item.amount.toStringAsFixed(2)} ر.س'),
                                          ))
                                      .toList(),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),
                            ],

                            // Optional future challenge data must be server-supplied.
                            if (summary.challenges.isNotEmpty) ...[
                              AurexSectionCard(
                                title: 'التحديات والأهداف النشطة',
                                child: Column(
                                  children: summary.challenges.map((c) {
                                    final current =
                                        (c['current'] as num?)?.toInt() ?? 0;
                                    final target =
                                        (c['target'] as num?)?.toInt() ?? 1;
                                    final ratio =
                                        (current / (target <= 0 ? 1 : target))
                                            .clamp(0.0, 1.0);
                                    return Container(
                                      margin: const EdgeInsets.only(
                                          bottom: AppSpacing.sm),
                                      padding:
                                          const EdgeInsets.all(AppSpacing.sm),
                                      decoration: BoxDecoration(
                                        color: tokens.surfaceSubtle,
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  (c['title'] ?? '').toString(),
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .titleSmall,
                                                ),
                                              ),
                                              if (c['reward_points'] != null)
                                                Text(
                                                  '+${c['reward_points']} نقطة',
                                                  style: TextStyle(
                                                      color: tokens.success,
                                                      fontWeight:
                                                          FontWeight.w700),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                                AppSpacing.pillRadius),
                                            child: LinearProgressIndicator(
                                                value: ratio, minHeight: 7),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '$current / $target توصيلة',
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelSmall,
                                          ),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),
                            ],

                            // History
                            AurexSectionCard(
                              title: 'سجل المكافآت',
                              child: summary.history.isEmpty
                                  ? const Padding(
                                      padding: EdgeInsets.symmetric(
                                          vertical: AppSpacing.md),
                                      child: Text(
                                        'لا توجد مكافآت مسجلة حتى الآن.',
                                        textAlign: TextAlign.center,
                                      ),
                                    )
                                  : Column(
                                      children: summary.history.map((item) {
                                        return ListTile(
                                          contentPadding: EdgeInsets.zero,
                                          leading: CircleAvatar(
                                            backgroundColor:
                                                tokens.successSurface,
                                            child: Icon(Icons.stars_rounded,
                                                color: tokens.success,
                                                size: 20),
                                          ),
                                          title: Text(item.title),
                                          subtitle: item.description != null
                                              ? Text(item.description!)
                                              : null,
                                          trailing: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.end,
                                            children: [
                                              if (item.points > 0)
                                                Text(
                                                  '+${item.points} نقطة',
                                                  style: TextStyle(
                                                      color: tokens.info,
                                                      fontWeight:
                                                          FontWeight.w700),
                                                ),
                                              if (item.amount > 0)
                                                Text(
                                                  '+${item.amount.toStringAsFixed(2)} ر.س',
                                                  style: TextStyle(
                                                      color: tokens.success,
                                                      fontWeight:
                                                          FontWeight.w700),
                                                ),
                                            ],
                                          ),
                                        );
                                      }).toList(),
                                    ),
                            ),
                            const SizedBox(height: AppSpacing.xl),
                          ],
                        ),
                      ),
                    ),
                  ),
      ),
    );
  }
}
