import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_constants.dart';
import '../../core/network/api_client.dart';
import '../../core/widgets/app_async_state.dart';
import '../../core/widgets/vendor_ui_kit.dart';
import '../vendor_account/vendor_account.dart';

class VendorFinanceTab extends StatefulWidget {
  const VendorFinanceTab({super.key, this.initialSubTab = 0, this.onOpenKybBank});

  final int initialSubTab;
  final VoidCallback? onOpenKybBank;

  @override
  State<VendorFinanceTab> createState() => _VendorFinanceTabState();
}

class _VendorFinanceTabState extends State<VendorFinanceTab> {
  late int _subTab = widget.initialSubTab;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              ChoiceChip(
                selected: _subTab == 0,
                onSelected: (_) => setState(() => _subTab = 0),
                avatar: const Icon(Icons.account_balance_wallet_outlined, size: 17),
                label: const Text('المحفظة والتسويات'),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                selected: _subTab == 1,
                onSelected: (_) => setState(() => _subTab = 1),
                avatar: const Icon(Icons.insights_rounded, size: 17),
                label: const Text('التقارير والتحليلات'),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: _subTab == 0
              ? VendorWalletScreen(embedded: true, onOpenKybBank: widget.onOpenKybBank)
              : const VendorReportsScreen(embedded: true),
        ),
      ],
    );
  }
}

// Screen 18: Reports & Analytics
class VendorReportsScreen extends StatefulWidget {
  const VendorReportsScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  State<VendorReportsScreen> createState() => _VendorReportsScreenState();
}

class _VendorReportsScreenState extends State<VendorReportsScreen> {
  final ApiClient _api = ApiClient();
  bool _loading = true;
  String? _error;
  String _period = '30d';
  Map<String, dynamic> _data = <String, dynamic>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Map<String, dynamic> _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
  List<Map<String, dynamic>> _list(dynamic v) =>
      v is List ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : <Map<String, dynamic>>[];

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await _api.get('${AppConstants.vendorReportsPath}?period=$_period');
      if (mounted) {
        setState(() {
          _data = _map(res['data']);
          _loading = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.detailedMessage;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'تعذر تحميل تقارير الأداء المالي.';
          _loading = false;
        });
      }
    }
  }

  Future<void> _exportCsv() async {
    try {
      final csv = await _api.getRawText('${AppConstants.vendorReportsExportPath}?period=$_period');
      await Clipboard.setData(ClipboardData(text: csv));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تصدير التقرير بصيغة CSV UTF-8 ونسخه للحافظة بنجاح.')),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.detailedMessage), backgroundColor: const Color(AppColors.error)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const AppLoadingState(message: 'جارٍ تحليل البيانات المالية والتشغيلية...');
    if (_error != null) return AppErrorState(message: _error!, onRetry: _load);

    final kpis = _map(_data['kpis']);
    final periodInfo = _map(_data['period']);
    final daily = _list(_data['daily']);
    final topProducts = _list(_data['top_products']);
    final topServices = _list(_data['top_services']);

    const periods = <(String, String)>[
      ('today', 'اليوم'),
      ('7d', '7 أيام'),
      ('30d', '30 يومًا'),
      ('90d', '90 يومًا'),
      ('year', 'سنة كاملة'),
    ];

    final body = RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 38,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: periods.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, idx) => ChoiceChip(
                      selected: _period == periods[idx].$1,
                      onSelected: (_) {
                        _period = periods[idx].$1;
                        _load();
                      },
                      label: Text(periods[idx].$2),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: _exportCsv,
                icon: const Icon(Icons.download_rounded, size: 17),
                label: const Text('تصدير CSV'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'النطاق الزمني: ${periodInfo['from'] ?? ''} إلى ${periodInfo['to'] ?? ''} (${periodInfo['label'] ?? ''})',
            style: const TextStyle(color: Color(AppColors.textSecondary), fontSize: 12.5),
          ),
          const SizedBox(height: 12),
          VendorResponsiveGrid(
            smallMobileColumns: 1,
            mobileColumns: 2,
            tabletColumns: 3,
            desktopColumns: 3,
            children: [
              VendorKpiCard(
                label: 'إجمالي المبيعات',
                value: '${kpis['sales_total'] ?? 0} SAR',
                icon: Icons.payments_outlined,
              ),
              VendorKpiCard(
                label: 'صافي أرباح المتجر',
                value: '${kpis['vendor_earnings'] ?? 0} SAR',
                icon: Icons.trending_up_rounded,
                accentColor: const Color(AppColors.success),
              ),
              VendorKpiCard(
                label: 'عمولات المنصة',
                value: '${kpis['commission_total'] ?? 0} SAR',
                icon: Icons.percent_rounded,
                accentColor: const Color(AppColors.executiveNavy),
              ),
              VendorKpiCard(
                label: 'إجمالي المرتجعات المعتمدة',
                value: '${kpis['returns_total'] ?? 0} SAR',
                subtitle: 'عدد المرتجعات: ${kpis['returns_count'] ?? 0}',
                icon: Icons.assignment_return_outlined,
                accentColor: const Color(AppColors.warning),
              ),
              VendorKpiCard(
                label: 'تقييم المخزون الحالي',
                value: '${kpis['inventory_valuation'] ?? 0} SAR',
                subtitle: 'أصناف منخفضة: ${kpis['low_stock_skus'] ?? 0}',
                icon: Icons.warehouse_outlined,
              ),
              VendorKpiCard(
                label: 'الطلبات والخدمات المنجزة',
                value: '${(kpis['completed_orders'] ?? 0)} / ${(kpis['completed_services'] ?? 0)}',
                subtitle: 'منتجات / خدمات مكتملة',
                icon: Icons.task_alt_rounded,
                accentColor: const Color(AppColors.success),
              ),
            ],
          ),
          const SizedBox(height: 16),
          VendorSectionCard(
            title: 'منحنى الأداء اليومي للمبيعات',
            subtitle: 'تطور المبيعات اليومية خلال الفترة المحددة',
            child: daily.isEmpty
                ? const Text('لا توجد بيانات يومية مسجلة في هذه الفترة.')
                : SizedBox(
                    height: 140,
                    child: _DailyBarChart(rows: daily),
                  ),
          ),
          const SizedBox(height: 16),
          VendorResponsiveGrid(
            mobileColumns: 1,
            tabletColumns: 2,
            desktopColumns: 2,
            children: [
              VendorSectionCard(
                title: 'أعلى المنتجات مبيعًا',
                child: topProducts.isEmpty
                    ? const Text('لا توجد مبيعات منتجات مسجلة.')
                    : Column(
                        children: [
                          for (final p in topProducts)
                            ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(p['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                              subtitle: Text('الكمية المباعة: ${p['quantity']}'),
                              trailing: Text('${p['sales_total']} ر.س', style: const TextStyle(fontFamily: 'Poppins')),
                            ),
                        ],
                      ),
              ),
              VendorSectionCard(
                title: 'أكثر الخدمات طلبًا',
                child: topServices.isEmpty
                    ? const Text('لا توجد طلبات خدمات مسجلة.')
                    : Column(
                        children: [
                          for (final s in topServices)
                            ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(s['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                              subtitle: Text('مكتملة: ${s['completed_count']}'),
                              trailing: Text('${s['requests_count']} طلب'),
                            ),
                        ],
                      ),
              ),
            ],
          ),
        ],
      ),
    );

    return widget.embedded
        ? body
        : Scaffold(appBar: AppBar(title: const Text('التقارير والتحليلات المالية')), body: body);
  }
}

class _DailyBarChart extends StatelessWidget {
  const _DailyBarChart({required this.rows});

  final List<Map<String, dynamic>> rows;

  @override
  Widget build(BuildContext context) {
    final slice = rows.length > 14 ? rows.sublist(rows.length - 14) : rows;
    double maxVal = 1;
    for (final r in slice) {
      final v = (r['sales_total'] is num) ? (r['sales_total'] as num).toDouble() : 0.0;
      if (v > maxVal) maxVal = v;
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final r in slice)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: FractionallySizedBox(
                        heightFactor: (((r['sales_total'] is num ? (r['sales_total'] as num).toDouble() : 0.0) / maxVal)
                            .clamp(0.08, 1.0)),
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(6),
                            gradient: const LinearGradient(
                              colors: [Color(AppColors.electricViolet), Color(AppColors.executiveNavy)],
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    (r['date']?.toString() ?? '').length >= 5
                        ? r['date'].toString().substring(r['date'].toString().length - 5)
                        : '',
                    style: const TextStyle(fontFamily: 'Poppins', fontSize: 9.5, color: Color(AppColors.textMuted)),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
