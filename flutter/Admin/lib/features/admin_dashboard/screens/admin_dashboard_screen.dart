import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../controllers/admin_dashboard_controller.dart';
import '../models/admin_dashboard_model.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key, required this.onNavigate});
  final ValueChanged<int> onNavigate;
  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  late final AdminDashboardController _controller;
  @override
  void initState() {
    super.initState();
    _controller = AdminDashboardController();
    WidgetsBinding.instance.addPostFrameCallback((_) => _controller.load());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: _controller,
      builder: (_, __) {
        if (_controller.status == DashboardStatus.loading && _controller.dashboard == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (_controller.status == DashboardStatus.error && _controller.dashboard == null) {
          return _ErrorState(message: _controller.errorMessage ?? 'تعذر تحميل البيانات.', onRetry: _controller.load);
        }
        final data = _controller.dashboard;
        if (data == null) return _ErrorState(message: 'لا توجد بيانات لوحة التحكم.', onRetry: _controller.load);
        return RefreshIndicator(onRefresh: _controller.load, child: _body(context, data));
      });

  Widget _body(BuildContext context, AdminDashboardModel data) {
    final avgOrder = data.stats.orders > 0 ? (data.kpis.finance.paidSales / data.stats.orders) : 0.0;
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Header(controller: _controller),
          const SizedBox(height: 16),
          // 1) 2x2 Clean White SaaS KPI Grid matching reference mockup
          _SaaSMockupKpiGrid(stats: data.stats, paidSales: data.kpis.finance.paidSales),
          const SizedBox(height: 18),
          // 2) Revenue Dual Smooth Bezier Curve Card + Orders Vertical Rounded Bar Chart Card
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 960;
              final revenueCard = _RevenueDualCurveCard(
                paidSales: data.kpis.finance.paidSales,
                avgOrder: avgOrder,
                salesPoints: data.trends.sales,
                orderPoints: data.trends.orders,
                periodLabel: _periodArabicLabel(_controller.period),
              );
              final ordersBarCard = _OrdersBarChartCard(
                totalOrders: data.stats.orders,
                points: data.trends.orders,
              );
              return wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 3, child: revenueCard),
                        const SizedBox(width: 18),
                        Expanded(flex: 2, child: ordersBarCard),
                      ],
                    )
                  : Column(children: [revenueCard, const SizedBox(height: 18), ordersBarCard]);
            },
          ),
          const SizedBox(height: 20),
          // 3) Recent Orders (with Royal Blue status pills matching mockup) & Recent Complaints
          LayoutBuilder(builder: (context, constraints) {
            final wide = constraints.maxWidth >= 1000;
            final recentOrders = _RecentOrders(items: data.recentOrders, onNavigate: widget.onNavigate);
            final recentComplaints = _RecentComplaints(items: data.recentComplaints, onNavigate: widget.onNavigate);
            return wide
                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: recentOrders),
                    const SizedBox(width: 20),
                    Expanded(child: recentComplaints)
                  ])
                : Column(children: [recentOrders, const SizedBox(height: 18), recentComplaints]);
          }),
          const SizedBox(height: 20),
          // 4) Pending Governance Actions & Risk Alerts
          LayoutBuilder(builder: (context, constraints) {
            final wide = constraints.maxWidth >= 1000;
            final pending = _PendingActions(actions: data.pendingActions, onNavigate: widget.onNavigate);
            final risk = _RiskPanel(alerts: data.riskAlerts, onNavigate: widget.onNavigate);
            return wide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [Expanded(child: pending), const SizedBox(width: 20), Expanded(child: risk)])
                : Column(children: [pending, const SizedBox(height: 18), risk]);
          }),
          const SizedBox(height: 20),
          // Preserve the detailed operational metrics and status summaries
          // alongside the newer overview cards.
          ExpansionTile(
            title: const Text('تفاصيل المؤشرات والاتجاهات'),
            children: [
              _KpiSection(kpis: data.kpis),
              const SizedBox(height: 16),
              _TrendPanel(trends: data.trends),
              const SizedBox(height: 16),
              _OrdersOverview(items: data.ordersOverview),
            ],
          ),
          const SizedBox(height: 20),
          _StatsGrid(stats: data.stats),
          const SizedBox(height: 20),
          _Panel(
              title: 'آخر النشاطات',
              child: data.recentActivities.isEmpty
                  ? const _EmptyState(text: 'لا توجد نشاطات مسجلة بعد.')
                  : Column(
                      children: data.recentActivities
                          .take(8)
                          .map((item) => ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const CircleAvatar(
                                  backgroundColor: Color(0xFFEEF2FF),
                                  child: Icon(Icons.history, color: Color(0xFF3259E8))),
                              title: Text(item.description.isEmpty ? item.action : item.description,
                                  maxLines: 2, overflow: TextOverflow.ellipsis),
                              subtitle: Text(
                                  '${item.userName.isEmpty ? 'النظام' : item.userName} • ${_formatDate(item.createdAt)}')))
                          .toList())),
        ],
      ),
    );
  }

  String _periodArabicLabel(String period) => switch (period) {
        'today' => 'اليوم',
        'week' => 'أسبوعي',
        'month' => 'شهري',
        'year' => 'سنوي',
        _ => 'إجمالي',
      };
}

class _SaaSMockupKpiGrid extends StatelessWidget {
  const _SaaSMockupKpiGrid({required this.stats, required this.paidSales});
  final DashboardStats stats;
  final double paidSales;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? const Color(0xFF1F2330) : Colors.white;
    final titleColor = isDark ? const Color(0xFF9DA5BD) : const Color(0xFF7B839C);
    final valueColor = isDark ? Colors.white : const Color(0xFF181C2E);

    final items = <(IconData, String, String)>[
      (Icons.grid_view_rounded, 'إجمالي الأقسام والمنتجات', '${stats.categories + stats.products}'),
      (Icons.shopping_bag_outlined, 'إجمالي الطلبات', '${stats.orders}'),
      (Icons.people_outline_rounded, 'إجمالي العملاء', '${stats.customers}'),
      (Icons.payments_outlined, 'إجمالي الإيرادات', '${paidSales.toStringAsFixed(0)} ر.س'),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 900 ? 4 : 2;
        const spacing = 14.0;
        final itemWidth = (constraints.maxWidth - (cols - 1) * spacing) / cols;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final item in items)
              Container(
                width: itemWidth,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(isDark ? 0.16 : 0.03),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: const Color(0xFFEEF2FF),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(item.$1, size: 18, color: const Color(0xFF3259E8)),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            item.$2,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: titleColor),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      item.$3,
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: valueColor),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _RevenueDualCurveCard extends StatelessWidget {
  const _RevenueDualCurveCard({
    required this.paidSales,
    required this.avgOrder,
    required this.salesPoints,
    required this.orderPoints,
    required this.periodLabel,
  });

  final double paidSales;
  final double avgOrder;
  final List<DashboardTrendPoint> salesPoints;
  final List<DashboardTrendPoint> orderPoints;
  final String periodLabel;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? const Color(0xFF1F2330) : Colors.white;
    final textPrimary = isDark ? Colors.white : const Color(0xFF181C2E);
    const muted = Color(0xFF7B839C);

    final primarySeries =
        salesPoints.isNotEmpty ? salesPoints.map((e) => e.total).toList() : const <double>[18, 36, 28, 54, 42, 68, 61];
    final secondarySeries =
        orderPoints.isNotEmpty ? orderPoints.map((e) => e.total).toList() : const <double>[12, 22, 34, 29, 48, 39, 52];

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.16 : 0.03),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('الإيرادات', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: textPrimary)),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF282E40) : const Color(0xFFF3F5FB),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(periodLabel,
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: muted)),
                    const SizedBox(width: 4),
                    const Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: muted),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        CircleAvatar(radius: 4, backgroundColor: Color(0xFF3259E8)),
                        SizedBox(width: 6),
                        Text('صافي الإيرادات', style: TextStyle(fontSize: 11.5, color: muted)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${paidSales.toStringAsFixed(0)} ر.س',
                      style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: textPrimary),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        CircleAvatar(radius: 4, backgroundColor: Color(0xFF1CC8E8)),
                        SizedBox(width: 6),
                        Text('متوسط الطلب', style: TextStyle(fontSize: 11.5, color: muted)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${avgOrder.toStringAsFixed(0)} ر.س',
                      style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: textPrimary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 145,
            width: double.infinity,
            child: CustomPaint(
              painter: _DualSmoothCurvePainter(
                primary: primarySeries,
                secondary: secondarySeries,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DualSmoothCurvePainter extends CustomPainter {
  const _DualSmoothCurvePainter({required this.primary, required this.secondary});
  final List<double> primary;
  final List<double> secondary;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = const Color(0xFFE8ECF6)
      ..strokeWidth = 1;
    for (var i = 1; i <= 3; i++) {
      final y = size.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    _drawSmoothSeries(canvas, size, secondary, const Color(0xFF1CC8E8), fill: false, highlightPeak: false);
    _drawSmoothSeries(canvas, size, primary, const Color(0xFF3259E8), fill: true, highlightPeak: true);
  }

  void _drawSmoothSeries(
    Canvas canvas,
    Size size,
    List<double> values,
    Color color, {
    required bool fill,
    required bool highlightPeak,
  }) {
    final pts = values.length >= 2 ? values : <double>[10, 25, 18, 40, 32, 50];
    var maxVal = pts.fold<double>(0, (m, v) => v > m ? v : m);
    if (maxVal <= 0) maxVal = 1;

    final offsets = <Offset>[];
    for (var i = 0; i < pts.length; i++) {
      final x = pts.length == 1 ? size.width / 2 : size.width * i / (pts.length - 1);
      final normalized = (pts[i] / maxVal).clamp(0.08, 1.0);
      final y = size.height - (normalized * (size.height - 22)) - 8;
      offsets.add(Offset(x, y));
    }

    final path = Path()..moveTo(offsets.first.dx, offsets.first.dy);
    for (var i = 0; i < offsets.length - 1; i++) {
      final p0 = offsets[i];
      final p1 = offsets[i + 1];
      final midX = (p0.dx + p1.dx) / 2;
      path.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }

    if (fill) {
      final fillPath = Path.from(path)
        ..lineTo(offsets.last.dx, size.height)
        ..lineTo(offsets.first.dx, size.height)
        ..close();
      final fillPaint = Paint()
        ..shader = LinearGradient(
          colors: [color.withOpacity(0.20), color.withOpacity(0.0)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
      canvas.drawPath(fillPath, fillPaint);
    }

    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, strokePaint);

    if (highlightPeak && offsets.isNotEmpty) {
      final focus = offsets[offsets.length ~/ 2];
      canvas.drawCircle(focus, 6, Paint()..color = Colors.white);
      canvas.drawCircle(
        focus,
        6,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DualSmoothCurvePainter oldDelegate) =>
      oldDelegate.primary != primary || oldDelegate.secondary != secondary;
}

class _OrdersBarChartCard extends StatelessWidget {
  const _OrdersBarChartCard({required this.totalOrders, required this.points});
  final int totalOrders;
  final List<DashboardTrendPoint> points;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? const Color(0xFF1F2330) : Colors.white;
    final textPrimary = isDark ? Colors.white : const Color(0xFF181C2E);
    const royalBlue = Color(0xFF3259E8);
    const periwinkle = Color(0xFFDCE3FC);

    final raw = points.isNotEmpty ? points.take(7).map((e) => e.total).toList() : <double>[28, 44, 62, 38, 84, 52, 47];
    var maxVal = raw.fold<double>(0, (m, v) => v > m ? v : m);
    if (maxVal <= 0) maxVal = 1;
    var peakIdx = 0;
    for (var i = 0; i < raw.length; i++) {
      if (raw[i] >= raw[peakIdx]) peakIdx = i;
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.16 : 0.03),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('الطلبات', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: textPrimary)),
              const Spacer(),
              const Text('حركة الطلبات', style: TextStyle(fontSize: 11.5, color: Color(0xFF7B839C))),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '$totalOrders',
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: textPrimary),
          ),
          const SizedBox(height: 22),
          SizedBox(
            height: 145,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (var i = 0; i < raw.length; i++)
                  Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Container(
                        width: 18,
                        height: 24 + 96 * (raw[i] / maxVal).clamp(0.1, 1.0),
                        decoration: BoxDecoration(
                          color: i == peakIdx ? royalBlue : periwinkle,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${i + 1}',
                        style: const TextStyle(fontSize: 10.5, color: Color(0xFF7B839C), fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.controller});
  final AdminDashboardController controller;
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('مركز التشغيل',
              style: Theme.of(context)
                  .textTheme
                  .headlineMedium
                  ?.copyWith(fontWeight: FontWeight.w800, color: const Color(AppColors.darkBlue))),
          const SizedBox(height: 5),
          Text('قرارات يومية مبنية على بيانات AurexSafe • آخر تحديث ${_formatDateTime(DateTime.now())}',
              style: const TextStyle(color: Color(AppColors.textSecondary))),
        ])),
        IconButton(
          tooltip: 'اختيار فترة مخصصة',
          onPressed: controller.isLoading
              ? null
              : () async {
                  final range = await showDateRangePicker(
                      context: context,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now(),
                      initialDateRange: controller.customRange);
                  if (range != null) controller.load(selectedPeriod: 'all', selectedRange: range);
                },
          icon: const Icon(Icons.date_range_outlined, color: Color(AppColors.darkBlue)),
        ),
        DropdownButton<String>(
            value: controller.period,
            items: const [
              DropdownMenuItem(value: 'today', child: Text('اليوم')),
              DropdownMenuItem(value: 'week', child: Text('هذا الأسبوع')),
              DropdownMenuItem(value: 'month', child: Text('هذا الشهر')),
              DropdownMenuItem(value: 'year', child: Text('هذه السنة')),
              DropdownMenuItem(value: 'all', child: Text('كل الفترات'))
            ],
            onChanged: controller.isLoading
                ? null
                : (value) {
                    if (value != null) {
                      controller.customRange = null;
                      controller.load(selectedPeriod: value);
                    }
                  }),
      ],
    );
  }
}

class _KpiSection extends StatelessWidget {
  const _KpiSection({required this.kpis});
  final DashboardKpis kpis;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) {
        final cards = [
          _KpiCard(
              title: 'مستخدمون جدد',
              value: kpis.operations.newUsers,
              icon: Icons.person_add_alt_1_outlined,
              color: const Color(AppColors.vendorWine)),
          _KpiCard(
              title: 'طلبات جديدة',
              value: kpis.operations.newOrders,
              icon: Icons.shopping_cart_outlined,
              color: const Color(AppColors.orange)),
          _KpiCard(
              title: 'طلبات مكتملة',
              value: kpis.operations.completedOrders,
              icon: Icons.check_circle_outline,
              color: const Color(AppColors.success)),
          _KpiCard(
              title: 'شكاوى مفتوحة',
              value: kpis.operations.openComplaints,
              icon: Icons.report_problem_outlined,
              color: const Color(AppColors.error)),
          _KpiCard(
              title: 'مبيعات مدفوعة',
              value: kpis.finance.paidSales,
              suffix: ' ر.س',
              icon: Icons.payments_outlined,
              color: const Color(AppColors.darkBlue))
        ];
        final width = constraints.maxWidth >= 1250
            ? (constraints.maxWidth - 56) / 5
            : constraints.maxWidth >= 760
                ? (constraints.maxWidth - 28) / 3
                : constraints.maxWidth >= 500
                    ? (constraints.maxWidth - 14) / 2
                    : constraints.maxWidth;
        return Wrap(
            spacing: 14, runSpacing: 14, children: cards.map((card) => SizedBox(width: width, child: card)).toList());
      });
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({required this.title, required this.value, required this.icon, required this.color, this.suffix = ''});
  final String title, suffix;
  final num value;
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) => Card(
      child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            CircleAvatar(backgroundColor: color.withOpacity(.12), child: Icon(icon, color: color)),
            const SizedBox(width: 12),
            Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 12, color: Color(AppColors.textSecondary))),
              const SizedBox(height: 5),
              Text('${value is double ? value.toStringAsFixed(2) : value}$suffix',
                  style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: Color(AppColors.darkBlue)))
            ]))
          ])));
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.stats});
  final DashboardStats stats;
  @override
  Widget build(BuildContext context) {
    final cards = [
      _StatCard(
          title: 'المستخدمون',
          value: stats.users,
          subtitle: '${stats.customers} عميل و${stats.vendors} تاجر',
          icon: Icons.people_outline,
          color: const Color(AppColors.vendorWine)),
      _StatCard(
          title: 'التجار',
          value: stats.vendors,
          subtitle: 'حسابات التجار',
          icon: Icons.storefront_outlined,
          color: const Color(AppColors.success)),
      _StatCard(
          title: 'المنتجات',
          value: stats.products,
          subtitle: '${stats.productsPending} بانتظار المراجعة',
          icon: Icons.inventory_2_outlined,
          color: const Color(AppColors.brandBurgundy)),
      _StatCard(
          title: 'الخدمات',
          value: stats.services,
          subtitle: '${stats.servicesPending} بانتظار المراجعة',
          icon: Icons.handyman_outlined,
          color: const Color(AppColors.orange)),
      _StatCard(
          title: 'طلبات المنتجات',
          value: stats.orders,
          subtitle: 'إجمالي الطلبات',
          icon: Icons.shopping_cart_outlined,
          color: const Color(AppColors.vendorWine)),
      _StatCard(
          title: 'طلبات الخدمات',
          value: stats.serviceRequests,
          subtitle: 'إجمالي الطلبات',
          icon: Icons.assignment_outlined,
          color: const Color(AppColors.vendorWine))
    ];
    return LayoutBuilder(builder: (context, constraints) {
      final columns = constraints.maxWidth >= 1250
          ? 6
          : constraints.maxWidth >= 850
              ? 3
              : constraints.maxWidth >= 520
                  ? 2
                  : 1;
      final width = (constraints.maxWidth - (columns - 1) * 14) / columns;
      return Wrap(
          spacing: 14, runSpacing: 14, children: cards.map((card) => SizedBox(width: width, child: card)).toList());
    });
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard(
      {required this.title, required this.value, required this.subtitle, required this.icon, required this.color});
  final String title, subtitle;
  final int value;
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) => Card(
      child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CircleAvatar(backgroundColor: color.withOpacity(.12), child: Icon(icon, color: color)),
            const SizedBox(height: 13),
            Text(title, style: const TextStyle(color: Color(AppColors.textSecondary))),
            const SizedBox(height: 4),
            Text('$value',
                style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: Color(AppColors.darkBlue))),
            const SizedBox(height: 3),
            Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: color))
          ])));
}

class _PendingActions extends StatelessWidget {
  const _PendingActions({required this.actions, required this.onNavigate});
  final DashboardPendingActions actions;
  final ValueChanged<int> onNavigate;
  @override
  Widget build(BuildContext context) {
    final items = [
      _PendingItem('تجار بانتظار الاعتماد', actions.vendorsPending, Icons.storefront_outlined, 2,
          const Color(AppColors.success)),
      _PendingItem('منتجات بانتظار المراجعة', actions.productsPending, Icons.inventory_2_outlined, 4,
          const Color(AppColors.brandBurgundy)),
      _PendingItem(
          'خدمات بانتظار المراجعة', actions.servicesPending, Icons.handyman_outlined, 5, const Color(AppColors.orange)),
      _PendingItem(
          'طلبات جديدة', actions.ordersNew, Icons.shopping_cart_outlined, 6, const Color(AppColors.vendorWine)),
      _PendingItem(
          'شكاوى مفتوحة', actions.complaintsOpen, Icons.report_problem_outlined, 8, const Color(AppColors.error))
    ];
    return _Panel(
        title: 'الإجراءات المعلقة',
        child: Column(
            children: items.map((item) => _PendingRow(item: item, onTap: () => onNavigate(item.routeIndex))).toList()));
  }
}

class _PendingItem {
  const _PendingItem(this.title, this.count, this.icon, this.routeIndex, this.color);
  final String title;
  final int count;
  final IconData icon;
  final int routeIndex;
  final Color color;
}

class _PendingRow extends StatelessWidget {
  const _PendingRow({required this.item, required this.onTap});
  final _PendingItem item;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [
            CircleAvatar(
                radius: 20,
                backgroundColor: item.color.withOpacity(.12),
                child: Icon(item.icon, color: item.color, size: 20)),
            const SizedBox(width: 12),
            Expanded(child: Text(item.title, style: const TextStyle(fontWeight: FontWeight.w600))),
            Text('${item.count}', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: item.color)),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_left, size: 20, color: Color(AppColors.textSecondary))
          ])));
}

class _RiskPanel extends StatelessWidget {
  const _RiskPanel({required this.alerts, required this.onNavigate});
  final List<DashboardRiskAlert> alerts;
  final ValueChanged<int> onNavigate;
  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: 'مخاطر تحتاج متابعة',
      child: alerts.isEmpty
          ? const _EmptyState(text: 'لا توجد مخاطر نشطة ضمن الفترة.')
          : Column(
              children: alerts
                  .map((alert) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        onTap: alert.routeIndex == null ? null : () => onNavigate(alert.routeIndex!),
                        leading: Icon(Icons.warning_amber_rounded, color: _severityColor(alert.severity)),
                        title: Text(alert.label),
                        trailing: Text('${alert.total}',
                            style: TextStyle(fontWeight: FontWeight.w800, color: _severityColor(alert.severity))),
                      ))
                  .toList()),
    );
  }
}

class _TrendPanel extends StatelessWidget {
  const _TrendPanel({required this.trends});
  final DashboardTrends trends;
  @override
  Widget build(BuildContext context) {
    final values = [
      ...trends.orders.map((item) => item.total),
      ...trends.sales.map((item) => item.total),
      ...trends.complaints.map((item) => item.total)
    ];
    final max = values.fold<double>(0, (current, value) => value > current ? value : current);
    return _Panel(
      title: 'اتجاهات الفترة',
      child: Column(children: [
        _TrendRow(label: 'الطلبات', points: trends.orders, max: max, color: const Color(AppColors.orange)),
        _TrendRow(label: 'المبيعات المدفوعة', points: trends.sales, max: max, color: const Color(AppColors.darkBlue)),
        _TrendRow(label: 'الشكاوى', points: trends.complaints, max: max, color: const Color(AppColors.error)),
      ]),
    );
  }
}

class _TrendRow extends StatelessWidget {
  const _TrendRow({required this.label, required this.points, required this.max, required this.color});
  final String label;
  final List<DashboardTrendPoint> points;
  final double max;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final recent = points.length > 14 ? points.sublist(points.length - 14) : points;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        SizedBox(width: 115, child: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
        Expanded(
          child: recent.isEmpty
              ? const Text('لا توجد بيانات', style: TextStyle(color: Color(AppColors.textSecondary), fontSize: 12))
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: recent
                      .map((point) => Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 2),
                              child: Tooltip(
                                message: '${point.date}: ${point.total}',
                                child: Container(
                                  height: 12 + (max == 0 ? 0 : 62 * point.total / max),
                                  decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
                                ),
                              ),
                            ),
                          ))
                      .toList(),
                ),
        ),
      ]),
    );
  }
}

class _OrdersOverview extends StatelessWidget {
  const _OrdersOverview({required this.items});
  final List<DashboardStatusItem> items;
  @override
  Widget build(BuildContext context) {
    final max = items.fold<int>(0, (current, item) => item.total > current ? item.total : current);
    return _Panel(
      title: 'ملخص حالات الطلبات',
      child: items.isEmpty
          ? const _EmptyState(text: 'لا توجد حالات طلبات.')
          : Column(
              children: items.map((item) {
              final ratio = max == 0 ? 0.0 : item.total / max;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(children: [
                  SizedBox(width: 88, child: Text(item.statusLabel, style: const TextStyle(fontSize: 12))),
                  Expanded(
                      child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                              value: ratio,
                              minHeight: 11,
                              backgroundColor: const Color(AppColors.border),
                              color: _statusColor(item.status)))),
                  const SizedBox(width: 10),
                  SizedBox(
                      width: 30,
                      child: Text('${item.total}',
                          textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w700))),
                ]),
              );
            }).toList()),
    );
  }
}

class _RecentOrders extends StatelessWidget {
  const _RecentOrders({required this.items, required this.onNavigate});
  final List<DashboardRecentOrder> items;
  final ValueChanged<int> onNavigate;
  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: 'قائمة الطلبات الحديثة',
      trailing: TextButton(onPressed: () => onNavigate(6), child: const Text('عرض الكل')),
      child: items.isEmpty
          ? const _EmptyState(text: 'لا توجد طلبات حديثة.')
          : Column(
              children: items
                  .take(5)
                  .map((item) => Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: Theme.of(context).brightness == Brightness.dark
                              ? const Color(0xFF252A3A)
                              : const Color(0xFFF8F9FD),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 20,
                              backgroundColor: const Color(0xFFEEF2FF),
                              child: Text(
                                item.customerName.isNotEmpty ? item.customerName.characters.first.toUpperCase() : '#',
                                style: const TextStyle(
                                  color: Color(0xFF3259E8),
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.customerName.isNotEmpty ? item.customerName : item.orderNumber,
                                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${item.orderNumber} • ${_formatDate(item.createdAt)}',
                                    style: const TextStyle(fontSize: 11.5, color: Color(0xFF7B839C)),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '+${item.total.toStringAsFixed(2)} ${item.currency}',
                                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5),
                                ),
                                const SizedBox(height: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF3259E8),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    item.statusLabel,
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ))
                  .toList()),
    );
  }
}

class _RecentComplaints extends StatelessWidget {
  const _RecentComplaints({required this.items, required this.onNavigate});
  final List<DashboardRecentComplaint> items;
  final ValueChanged<int> onNavigate;
  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: 'أحدث الشكاوى',
      trailing: TextButton(onPressed: () => onNavigate(8), child: const Text('عرض الكل')),
      child: items.isEmpty
          ? const _EmptyState(text: 'لا توجد شكاوى حديثة.')
          : Column(
              children: items
                  .take(5)
                  .map((item) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const CircleAvatar(
                            backgroundColor: Color(AppColors.surface),
                            child: Icon(Icons.report_problem_outlined, color: Color(AppColors.orange))),
                        title: Text(item.ticketNumber, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle:
                            Text('${item.title} • ${item.customerName}', maxLines: 1, overflow: TextOverflow.ellipsis),
                        trailing: Text(item.status, style: TextStyle(fontSize: 11, color: _statusColor(item.status))),
                      ))
                  .toList()),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.title, required this.child, this.trailing});
  final String title;
  final Widget child;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Expanded(
                  child: Text(title,
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w800, color: Color(AppColors.darkBlue)))),
              if (trailing != null) trailing!
            ]),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.all(28),
      child: Text(text, textAlign: TextAlign.center, style: const TextStyle(color: Color(AppColors.textSecondary))));
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined, size: 54, color: Color(AppColors.orange)),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('إعادة المحاولة')),
          ],
        ),
      ),
    );
  }
}

Color _statusColor(String status) =>
    {
      'pending': const Color(AppColors.orange),
      'accepted': const Color(AppColors.vendorWine),
      'processing': const Color(AppColors.brandBurgundy),
      'shipped': const Color(AppColors.vendorWine),
      'delivered': const Color(AppColors.success),
      'completed': const Color(AppColors.success),
      'cancelled': const Color(AppColors.error),
      'in_progress': const Color(AppColors.brandBurgundy),
      'under_review': const Color(AppColors.orange),
      'resolved': const Color(AppColors.success),
      'rejected': const Color(AppColors.error)
    }[status] ??
    const Color(AppColors.darkBlue);
Color _severityColor(String severity) => severity == 'high'
    ? const Color(AppColors.error)
    : severity == 'medium'
        ? const Color(AppColors.orange)
        : const Color(AppColors.vendorWine);
String _formatDate(DateTime? value) {
  if (value == null) return 'بدون تاريخ';
  final local = value.toLocal();
  return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';
}

String _formatDateTime(DateTime? value) =>
    value == null ? 'غير محدد' : '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
