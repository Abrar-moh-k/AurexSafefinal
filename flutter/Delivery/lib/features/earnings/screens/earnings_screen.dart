import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_responsive.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_async_state.dart';
import '../../../core/widgets/aurex_section_card.dart';
import '../../../models/delivery_ops_models.dart';
import '../../../services/delivery_service.dart';
import '../../rewards/screens/rewards_screen.dart';
import '../../wallet/screens/wallet_screen.dart';

class EarningsScreen extends StatefulWidget {
  const EarningsScreen({super.key, required this.service});

  final DeliveryService service;

  @override
  State<EarningsScreen> createState() => _EarningsScreenState();
}

class _EarningsScreenState extends State<EarningsScreen> {
  EarningsSummary? _summary;
  DeliveryEarningsReport? _report;
  List<EarningEntry> _entries = const [];
  String _period = 'month';
  bool _loading = true;
  String? _error;

  static const _periods = <({String key, String label})>[
    (key: 'today', label: 'اليوم'),
    (key: 'week', label: 'الأسبوع'),
    (key: 'month', label: 'الشهر'),
    (key: 'year', label: 'السنة'),
  ];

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
        widget.service.earningsSummary(),
        widget.service.earningsReport(period: _period),
        widget.service.earnings(),
      ]);
      if (!mounted) return;
      setState(() {
        _summary = results[0] as EarningsSummary;
        _report = results[1] as DeliveryEarningsReport;
        _entries = results[2] as List<EarningEntry>;
      });
    } catch (e) {
      if (mounted)
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _switchPeriod(String next) async {
    if (_period == next) return;
    setState(() => _period = next);
    try {
      final report = await widget.service.earningsReport(period: next);
      if (mounted) setState(() => _report = report);
    } catch (_) {
      // Keep previous report if transient network error occurs.
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final summary = _summary;
    final report = _report;

    return Scaffold(
      appBar: AppBar(
        title: const Text('الأرباح والمحفظة'),
        actions: [
          IconButton(
            tooltip: 'المكافآت والحوافز',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                  builder: (_) =>
                      DeliveryRewardsScreen(service: widget.service)),
            ),
            icon: const Icon(Icons.emoji_events_outlined),
          ),
          IconButton(
            tooltip: 'سحب الأرباح والمحفظة',
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                    builder: (_) =>
                        DeliveryWalletScreen(service: widget.service)),
              );
              if (mounted) _load();
            },
            icon: const Icon(Icons.account_balance_wallet_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const AppLoadingState(message: 'جارٍ تحميل البيانات المالية...')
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
                            // Hero Financial Wallet Card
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
                                  Text(
                                    'الرصيد المتاح للسحب',
                                    style: TextStyle(
                                      color:
                                          AppColors.pureWhite.withOpacity(0.78),
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${summary!.availableBalance.toStringAsFixed(2)} ر.س',
                                    style: const TextStyle(
                                      color: AppColors.mintGreen,
                                      fontSize: 30,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.md),
                                  Wrap(
                                    spacing: AppSpacing.sm,
                                    runSpacing: AppSpacing.xs,
                                    children: [
                                      _BalancePill(
                                        label:
                                            'معلق: ${summary.pending.toStringAsFixed(2)} ر.س',
                                        color: AppColors.softLilac,
                                      ),
                                      _BalancePill(
                                        label:
                                            'مدفوع: ${summary.paid.toStringAsFixed(2)} ر.س',
                                        color: AppColors.mintGreen,
                                      ),
                                      if (summary.codEarningsHeld > 0)
                                        _BalancePill(
                                          label:
                                              'أرباح النقدي المعلقة: ${summary.codEarningsHeld.toStringAsFixed(2)} ر.س',
                                          color: const Color(0xFFFDE68A),
                                        ),
                                    ],
                                  ),
                                  if (summary.reconciliationRequired) ...[
                                    const SizedBox(height: AppSpacing.sm),
                                    const Text(
                                        'الرصيد يحتاج مراجعة مالية قبل السحب.',
                                        style: TextStyle(
                                            color: AppColors.pureWhite)),
                                  ],
                                  const SizedBox(height: AppSpacing.md),
                                  ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.softLilac,
                                      foregroundColor: AppColors.matteCharcoal,
                                    ),
                                    onPressed: () async {
                                      await Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => DeliveryWalletScreen(
                                              service: widget.service),
                                        ),
                                      );
                                      if (mounted) _load();
                                    },
                                    icon: const Icon(Icons.payments_outlined),
                                    label: const Text(
                                        'إدارة المحفظة وطلب سحب الأرباح'),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),

                            // Period Tabs
                            SizedBox(
                              height: 44,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: _periods.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(width: AppSpacing.xs),
                                itemBuilder: (_, i) {
                                  final p = _periods[i];
                                  return ChoiceChip(
                                    label: Text(p.label),
                                    selected: _period == p.key,
                                    onSelected: (_) => _switchPeriod(p.key),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),

                            // Period Financial Summary Report
                            if (report != null)
                              AurexSectionCard(
                                title: 'ملخص الفترة المالية',
                                subtitle: '${report.from} ← ${report.to}',
                                child: Column(
                                  children: [
                                    _MetricRow('أجور التوصيل الأساسية',
                                        '${report.grossEarnings.toStringAsFixed(2)} ر.س'),
                                    _MetricRow('المكافآت والحوافز',
                                        '+ ${report.bonuses.toStringAsFixed(2)} ر.س',
                                        color: tokens.success),
                                    _MetricRow('الخصومات',
                                        '- ${report.deductions.toStringAsFixed(2)} ر.س',
                                        color: tokens.danger),
                                    const Divider(),
                                    _MetricRow('صافي المستحقات',
                                        '${report.netEarnings.toStringAsFixed(2)} ر.س',
                                        bold: true),
                                    _MetricRow('عدد التوصيلات المكتملة',
                                        '${report.deliveriesCount}'),
                                    _MetricRow('متوسط الأجر لكل توصيلة',
                                        '${report.averagePerDelivery.toStringAsFixed(2)} ر.س'),
                                  ],
                                ),
                              ),
                            const SizedBox(height: AppSpacing.md),

                            // Per-delivery ledger
                            AurexSectionCard(
                              title: 'تفاصيل المستحقات حسب التوصيلة',
                              subtitle:
                                  'جميع القيم محسوبة وموثّقة من الخادم تلقائيًا',
                              child: _entries.isEmpty
                                  ? const Padding(
                                      padding: EdgeInsets.symmetric(
                                          vertical: AppSpacing.md),
                                      child: Text(
                                          'لا توجد حركات أرباح مسجّلة حتى الآن.',
                                          textAlign: TextAlign.center),
                                    )
                                  : Column(
                                      children: _entries.take(25).map((entry) {
                                        final isPaid = entry.status == 'paid';
                                        return ListTile(
                                          contentPadding: EdgeInsets.zero,
                                          leading: Container(
                                            width: 40,
                                            height: 40,
                                            decoration: BoxDecoration(
                                              color: isPaid
                                                  ? tokens.successSurface
                                                  : tokens.infoSurface,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: Icon(
                                              isPaid
                                                  ? Icons
                                                      .check_circle_outline_rounded
                                                  : Icons.schedule_rounded,
                                              color: isPaid
                                                  ? tokens.success
                                                  : tokens.info,
                                              size: 20,
                                            ),
                                          ),
                                          title: Text(entry.orderNumber ??
                                              'توصيلة #${entry.id}'),
                                          subtitle: Text(
                                            isPaid
                                                ? 'تم الصرف'
                                                : entry.statusLabel,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(
                                                    color: tokens.mutedText),
                                          ),
                                          trailing: Text(
                                            '${entry.amount.toStringAsFixed(2)} ر.س',
                                            style: TextStyle(
                                              color: isPaid
                                                  ? tokens.success
                                                  : Theme.of(context)
                                                      .colorScheme
                                                      .onSurface,
                                              fontWeight: FontWeight.w700,
                                            ),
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

class _BalancePill extends StatelessWidget {
  const _BalancePill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.16),
        borderRadius: BorderRadius.circular(AppSpacing.pillRadius),
      ),
      child: Text(
        label,
        style:
            TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow(this.label, this.value, {this.color, this.bold = false});

  final String label;
  final String value;
  final Color? color;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              label,
              style: bold
                  ? Theme.of(context).textTheme.titleSmall
                  : Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
