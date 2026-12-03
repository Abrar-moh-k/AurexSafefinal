import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_constants.dart';
import '../../core/network/api_client.dart';
import '../../core/widgets/app_async_state.dart';
import '../../core/widgets/vendor_ui_kit.dart';

class VendorOperationsTab extends StatefulWidget {
  const VendorOperationsTab(
      {super.key, this.initialSubTab = 0, this.apiClient});

  final int initialSubTab;
  final ApiClient? apiClient;

  @override
  State<VendorOperationsTab> createState() => _VendorOperationsTabState();
}

class _VendorOperationsTabState extends State<VendorOperationsTab> {
  late final ApiClient _api;
  late int _subTab = widget.initialSubTab;

  bool _loading = true;
  String? _error;

  List<Map<String, dynamic>> _orders = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _serviceRequests = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _rfqs = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _quotations = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _returns = <Map<String, dynamic>>[];

  String? _orderFilter;

  @override
  void initState() {
    super.initState();
    _api = widget.apiClient ?? ApiClient();
    _loadAll();
  }

  @override
  void dispose() {
    if (widget.apiClient == null) _api.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> _list(dynamic v) => v is List
      ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      : <Map<String, dynamic>>[];
  Map<String, dynamic> _map(dynamic v) =>
      v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final orderQuery = _orderFilter != null && _orderFilter!.isNotEmpty
          ? '?status=$_orderFilter'
          : '';
      final res = await Future.wait([
        _api.get('${AppConstants.vendorOrdersPath}$orderQuery'),
        _api.get(AppConstants.vendorServiceRequestsPath),
        _api.get(AppConstants.vendorRfqsPath),
        _api.get(AppConstants.vendorQuotationsPath),
        _api.get(AppConstants.vendorReturnsPath),
      ]);
      if (!mounted) return;
      setState(() {
        _orders = _list(res[0]['data']);
        _serviceRequests = _list(res[1]['data']);
        _rfqs = _list(res[2]['data']);
        _quotations = _list(res[3]['data']);
        _returns = _list(res[4]['data']);
        _loading = false;
      });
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
          _error = 'تعذر تحميل العمليات والطلبات.';
          _loading = false;
        });
      }
    }
  }

  void _toast(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: error
            ? const Color(AppColors.error)
            : const Color(AppColors.deepIndigo),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const tabs = <(String, IconData)>[
      ('طلبات المنتجات', Icons.shopping_bag_outlined),
      ('الخدمات والتقارير', Icons.engineering_outlined),
      ('عروض الأسعار RFQ', Icons.request_quote_outlined),
      ('المرتجعات والفحص', Icons.assignment_return_outlined),
    ];

    return Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: SizedBox(
            height: 42,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: tabs.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, idx) => ChoiceChip(
                selected: _subTab == idx,
                onSelected: (_) => setState(() => _subTab = idx),
                avatar: Icon(tabs[idx].$2, size: 17),
                label: Text(tabs[idx].$1),
              ),
            ),
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: _loading
              ? const AppLoadingState(
                  message: 'جارٍ مزامنة الطلبات والعمليات التشغيلية...')
              : _error != null
                  ? AppErrorState(message: _error!, onRetry: _loadAll)
                  : RefreshIndicator(
                      onRefresh: _loadAll,
                      child: switch (_subTab) {
                        0 => _buildOrdersView(),
                        1 => _buildServiceRequestsView(),
                        2 => _buildRfqView(),
                        _ => _buildReturnsView(),
                      },
                    ),
        ),
      ],
    );
  }

  // Screen 12 & Screen 13: Product Orders + Order Details & Packing Slip
  Widget _buildOrdersView() {
    const statuses = <(String?, String)>[
      (null, 'الكل'),
      ('pending', 'بانتظار القبول'),
      ('accepted', 'مقبول'),
      ('processing', 'قيد التجهيز'),
      ('ready_for_pickup', 'جاهز للمندوب'),
      ('shipped', 'تم الشحن'),
      ('delivered', 'تم التسليم'),
    ];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: statuses.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) => FilterChip(
              selected: _orderFilter == statuses[i].$1,
              onSelected: (_) {
                _orderFilter = statuses[i].$1;
                _loadAll();
              },
              label: Text(statuses[i].$2),
            ),
          ),
        ),
        const SizedBox(height: 12),
        const VendorAlertBanner(
          severity: 'info',
          title: 'ضبط حوكمة التسليم (Courier OTP)',
          message:
              'يجهّز التاجر الطلب ويحوّله إلى (جاهز لاستلام المندوب) مع بوليصة التحضير؛ ويُغلق التسليم النهائي حصريًا برمز OTP بين العميل ومندوب التوصيل.',
        ),
        const SizedBox(height: 12),
        if (_orders.isEmpty)
          const AppEmptyState(
            icon: Icons.inventory_2_outlined,
            message: 'لا توجد طلبات منتجات ضمن هذا التصنيف حاليًا.',
          )
        else
          for (final o in _orders) ...[
            _buildOrderCard(o),
            const SizedBox(height: 12),
          ],
      ],
    );
  }

  Widget _buildOrderCard(Map<String, dynamic> o) {
    final id = (o['id'] as num?)?.toInt() ?? 0;
    final status = o['status']?.toString() ?? 'pending';
    final customer = _map(o['customer']);
    final subtotal = o['vendor_subtotal'] ?? o['total'] ?? 0;

    final nextStatuses = switch (status) {
      'pending' => const [
          ('accepted', 'قبول الطلب'),
          ('cancelled', 'رفض/إلغاء')
        ],
      'accepted' => const [
          ('processing', 'بدء التجهيز'),
          ('ready_for_pickup', 'جاهز للمندوب')
        ],
      'processing' => const [
          ('ready_for_pickup', 'جاهز لاستلام المندوب'),
          ('shipped', 'تم التسليم للشحن')
        ],
      'ready_for_pickup' => const [('shipped', 'تم الشحن')],
      _ => const <(String, String)>[],
    };

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(AppColors.hairlineBorder)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  o['order_number']?.toString() ?? '#$id',
                  style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w700,
                      fontSize: 15.5),
                ),
              ),
              VendorStatusBadge(status: status),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'العميل: ${customer['name'] ?? 'عميل المنصة'} • حصة المتجر: $subtotal ر.س (${o['vendor_items_count'] ?? 1} أصناف)',
            style: const TextStyle(
                fontSize: 13, color: Color(AppColors.textSecondary)),
          ),
          if (o['vendor_can_update_status'] == false) ...[
            const SizedBox(height: 6),
            const Text(
                'الطلب يضم أكثر من متجر؛ يلزم تنسيق الإدارة لتغيير حالته.'),
          ],
          if (o['packing_notes'] != null &&
              o['packing_notes'].toString().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text('ملاحظات التحضير: ${o['packing_notes']}',
                style: const TextStyle(fontSize: 12.5)),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => _openPackingSlip(id),
                icon: const Icon(Icons.receipt_long_outlined, size: 17),
                label: const Text('بوليصة التحضير والتفاصيل'),
              ),
              for (final action in nextStatuses)
                if (o['vendor_can_update_status'] != false)
                  action.$1 == 'cancelled'
                      ? OutlinedButton(
                          onPressed: () => _updateOrderStatus(id, action.$1),
                          style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(AppColors.error)),
                          child: Text(action.$2),
                        )
                      : ElevatedButton(
                          onPressed: () => _updateOrderStatus(id, action.$1),
                          child: Text(action.$2),
                        ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _openPackingSlip(int orderId) async {
    try {
      final res = await _api
          .get('${AppConstants.vendorOrdersPath}/$orderId/packing-slip');
      final slip = _map(res['data']);
      final items = _list(slip['items']);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('بوليصة التحضير: ${slip['slip_number'] ?? ''}'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('رقم الطلب: ${slip['order_number']}',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text('العميل: ${_map(slip['customer'])['name'] ?? ''}'),
                  const Divider(height: 20),
                  for (final it in items)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(it['product_name']?.toString() ?? ''),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                              'SKU: ${it['sku'] ?? '-'} • الكمية: ${it['quantity']}'),
                          if (_map(it['variant']).isNotEmpty)
                            Text(
                                'الخيار: ${_map(it['variant'])['name'] ?? ''} — ${_map(it['variant'])['value'] ?? ''}'),
                          if (_list(it['stock_allocations']).isEmpty)
                            const Text(
                                'مصدر المخزون غير مسجل؛ يلزم التحقق للطلبات القديمة.')
                          else
                            for (final allocation
                                in _list(it['stock_allocations']))
                              Text(
                                  'المستودع: ${allocation['location_name'] ?? allocation['location_id']} • الكمية: ${allocation['quantity']}${allocation['restored'] == true ? ' • أُعيد المخزون' : ''}'),
                        ],
                      ),
                      trailing: Text('${it['line_total']} ر.س',
                          style: const TextStyle(fontFamily: 'Poppins')),
                    ),
                  const Divider(height: 20),
                  Text(
                    'إجمالي أصناف المتجر: ${slip['vendor_subtotal']} ر.س',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    slip['otp_notice']?.toString() ?? '',
                    style: const TextStyle(
                        fontSize: 12, color: Color(AppColors.executiveNavy)),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(
                    text:
                        'Slip ${slip['slip_number']} - Order ${slip['order_number']}'));
                Navigator.pop(ctx);
                _toast('تم نسخ بيانات البوليصة للحافظة.');
              },
              icon: const Icon(Icons.copy_rounded, size: 17),
              label: const Text('نسخ المرجع'),
            ),
            ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إغلاق')),
          ],
        ),
      );
    } on ApiException catch (e) {
      _toast(e.detailedMessage, error: true);
    }
  }

  Future<void> _updateOrderStatus(int orderId, String nextStatus) async {
    final notesCtrl = TextEditingController();
    final isCancel = nextStatus == 'cancelled';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isCancel ? 'تأكيد إلغاء الطلب' : 'تحديث حالة الطلب'),
        content: TextField(
          controller: notesCtrl,
          maxLines: 2,
          decoration: InputDecoration(
            labelText: isCancel
                ? 'سبب الإلغاء (إلزامي) *'
                : 'ملاحظات التغليف / التحضير للمندوب (اختياري)',
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('تراجع')),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('تأكيد')),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await _api.put(
        '${AppConstants.vendorOrdersPath}/$orderId/status',
        body: {
          'status': nextStatus,
          if (isCancel) 'reason': notesCtrl.text.trim(),
          if (!isCancel && notesCtrl.text.trim().isNotEmpty)
            'packing_notes': notesCtrl.text.trim(),
        },
      );
      _toast('تم تحديث حالة الطلب بنجاح.');
      await _loadAll();
    } on ApiException catch (e) {
      _toast(e.detailedMessage, error: true);
    } finally {
      notesCtrl.dispose();
    }
  }

  // Screen 14: Service Requests + Quote + Technical Site Visit Reports
  Widget _buildServiceRequestsView() {
    if (_serviceRequests.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(24),
        children: const [
          AppEmptyState(
            icon: Icons.engineering_outlined,
            message: 'لا توجد طلبات خدمات هندسية أو ميدانية حاليًا.',
          ),
        ],
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _serviceRequests.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, idx) {
        final sr = _serviceRequests[idx];
        final id = (sr['id'] as num?)?.toInt() ?? 0;
        final status = sr['request_status']?.toString() ?? 'pending';
        final service = _map(sr['service']);
        final reports = _list(sr['visit_reports']);

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(AppColors.hairlineBorder)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${sr['request_number'] ?? '#$id'} • ${service['name'] ?? 'خدمة ميدانية'}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                  ),
                  VendorStatusBadge(status: status),
                ],
              ),
              const SizedBox(height: 6),
              Text(sr['details']?.toString() ?? '',
                  style: const TextStyle(fontSize: 13)),
              if (sr['quoted_price'] != null) ...[
                const SizedBox(height: 6),
                Text(
                  'عرض السعر المعتمد: ${sr['quoted_price']} ر.س • الفني: ${sr['assigned_technician_name'] ?? 'غير محدد'}',
                  style: const TextStyle(
                    color: Color(AppColors.executiveNavy),
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
              ],
              if (reports.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  'التقارير الفنية المرفوعة: ${reports.length} (${reports.first['report_number'] ?? ''})',
                  style: const TextStyle(
                      color: Color(AppColors.success),
                      fontWeight: FontWeight.w700,
                      fontSize: 12),
                ),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (status == 'pending')
                    ElevatedButton(
                      onPressed: () async {
                        await _api.put(
                            '${AppConstants.vendorServiceRequestsPath}/$id/status',
                            body: {'status': 'accepted'});
                        _toast('تم قبول طلب الخدمة.');
                        await _loadAll();
                      },
                      child: const Text('قبول الطلب'),
                    ),
                  if (status == 'accepted' || status == 'in_progress') ...[
                    OutlinedButton.icon(
                      onPressed: () => _openServiceQuoteDialog(id),
                      icon: const Icon(Icons.price_change_outlined, size: 17),
                      label: const Text('تسعير وإسناد فني'),
                    ),
                    ElevatedButton.icon(
                      onPressed: () => _openVisitReportDialog(id),
                      icon: const Icon(Icons.fact_check_outlined, size: 17),
                      label: const Text('إصدار تقرير زيارة فني'),
                    ),
                  ],
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openServiceQuoteDialog(int id) async {
    final priceCtrl = TextEditingController();
    final techCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final notesCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إرسال عرض سعر فني وإسناد مهندس/فني'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: priceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                    labelText: 'قيمة التنفيذ المقترحة (ر.س) *'),
              ),
              const SizedBox(height: 10),
              TextField(
                  controller: techCtrl,
                  decoration: const InputDecoration(
                      labelText: 'اسم المهندس / الفني المكلف')),
              const SizedBox(height: 10),
              TextField(
                  controller: phoneCtrl,
                  decoration: const InputDecoration(labelText: 'جوال الفني')),
              const SizedBox(height: 10),
              TextField(
                  controller: notesCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                      labelText: 'نطاق العمل والملاحظات')),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('إرسال العرض')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _api.post(
        '${AppConstants.vendorServiceRequestsPath}/$id/quote',
        body: {
          'quoted_price': double.tryParse(priceCtrl.text) ?? 0,
          // Api\Vendor\ServiceRequestController::submitQuote validates these keys;
          // technician name/phone are not part of the quote contract.
          'quote_notes': _quoteNotes(techCtrl.text.trim(),
              phoneCtrl.text.trim(), notesCtrl.text.trim()),
        },
      );
      _toast('تم حفظ وإرسال عرض السعر الفني للعميل.');
      await _loadAll();
    } on ApiException catch (e) {
      _toast(e.detailedMessage, error: true);
    }
  }

  Future<void> _openVisitReportDialog(int id) async {
    final techCtrl = TextEditingController();
    final findingsCtrl = TextEditingController();
    final recCtrl = TextEditingController();
    bool markCompleted = true;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => AlertDialog(
          title: const Text('إصدار تقرير زيارة وفحص ميداني (SVR)'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                    controller: techCtrl,
                    decoration: const InputDecoration(
                        labelText: 'اسم المهندس الفاحص *')),
                const SizedBox(height: 10),
                TextField(
                  controller: findingsCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                      labelText: 'ملخص الفحص الفني وقراءات الضغط / الإنذار *'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: recCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                      labelText: 'التوصيات الفنية والاعتماد'),
                ),
                CheckboxListTile(
                  value: markCompleted,
                  onChanged: (v) => setModal(() => markCompleted = v ?? true),
                  title: const Text('اعتماد إغلاق وإنجاز طلب الخدمة'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('إلغاء')),
            ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('إصدار التقرير')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await _api.post(
        '${AppConstants.vendorServiceRequestsPath}/$id/reports',
        // Field names follow Api\Vendor\ServiceRequestController::storeVisitReport;
        // the previous keys (report_type/findings_summary/mark_completed) are not
        // validated and always produced a 422.
        body: {
          'technician_name': techCtrl.text.trim(),
          'visit_status': markCompleted ? 'completed' : 'inspected',
          'findings': findingsCtrl.text.trim(),
          'actions_taken': markCompleted
              ? 'تم تنفيذ أعمال الفحص والصيانة وإغلاق طلب الخدمة بعد الاعتماد.'
              : 'تم تنفيذ أعمال الفحص الميداني وإصدار تقرير الحالة الفنية.',
          if (recCtrl.text.trim().isNotEmpty)
            'recommendations': recCtrl.text.trim(),
          'safety_compliance_result': 'compliant',
          'mark_awaiting_confirmation': markCompleted,
        },
      );
      _toast('تم إصدار التقرير الفني وحفظه في سجل العميل.');
      await _loadAll();
    } on ApiException catch (e) {
      _toast(e.detailedMessage, error: true);
    }
  }

  // Screen 15: B2B RFQs & Vendor Quotations
  Widget _buildRfqView() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        VendorSectionCard(
          title: 'طلبات عروض الأسعار المفتوحة للمنشآت (B2B RFQs)',
          subtitle:
              'قدّم عروض أسعار رسمية شاملة الضريبة ومدة التوريد للمشاريع والمستودعات.',
          child: _rfqs.isEmpty
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text('لا توجد طلبات عروض أسعار مفتوحة حاليًا.'),
                )
              : Column(
                  children: [
                    for (final rfq in _rfqs)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${rfq['rfq_number'] ?? ''} • ${rfq['title'] ?? ''}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                            '${rfq['city'] ?? 'المملكة'} • ${rfq['description'] ?? ''}'),
                        trailing: rfq['my_quotation'] != null
                            ? VendorStatusBadge(
                                status: _map(rfq['my_quotation'])['status']
                                        ?.toString() ??
                                    'submitted')
                            : ElevatedButton(
                                onPressed: () =>
                                    _openSubmitQuotationDialog(rfq),
                                child: const Text('تقديم عرض سعر'),
                              ),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 16),
        VendorSectionCard(
          title: 'عروض الأسعار المرسلة من متجرك (${_quotations.length})',
          child: _quotations.isEmpty
              ? const Text('لم تقم بإرسال عروض أسعار بعد.')
              : Column(
                  children: [
                    for (final q in _quotations)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${q['quotation_number'] ?? ''} • ${q['total_amount']} ر.س',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                            'صالح حتى: ${q['valid_until'] ?? '-'} • التوريد خلال ${q['delivery_days'] ?? '-'} يوم'),
                        trailing: VendorStatusBadge(
                            status: q['status']?.toString() ?? 'submitted'),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Future<void> _openSubmitQuotationDialog(Map<String, dynamic> rfq) async {
    final rfqId = (rfq['id'] as num).toInt();
    final itemCtrl =
        TextEditingController(text: rfq['title']?.toString() ?? '');
    final qtyCtrl = TextEditingController(text: '10');
    final priceCtrl = TextEditingController();
    final daysCtrl = TextEditingController(text: '7');
    final validCtrl = TextEditingController(text: '2027-01-31');
    final termsCtrl =
        TextEditingController(text: 'يشمل التوريد وشهادة المطابقة والضمان.');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('تقديم عرض سعر لـ ${rfq['rfq_number']}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                  controller: itemCtrl,
                  decoration: const InputDecoration(
                      labelText: 'بيان البند / النظام *')),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: qtyCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'الكمية *'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: priceCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: 'سعر الوحدة (ر.س) *'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: daysCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: 'مدة التوريد (أيام)'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: validCtrl,
                      decoration: const InputDecoration(
                          labelText: 'صلاحية العرض (YYYY-MM-DD)'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                  controller: termsCtrl,
                  maxLines: 2,
                  decoration:
                      const InputDecoration(labelText: 'الشروط التجارية')),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('اعتماد وإرسال العرض')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _api.post(
        '${AppConstants.vendorRfqsPath}/$rfqId/quotations',
        // Api\Vendor\QuotationController::store requires delivery_days/validity_days
        // and reads the remaining terms from payment_terms/technical_notes.
        body: {
          'delivery_days': int.tryParse(daysCtrl.text) ?? 7,
          'validity_days': _validityDays(validCtrl.text.trim()),
          if (termsCtrl.text.trim().isNotEmpty)
            'payment_terms': termsCtrl.text.trim(),
          'items': [
            {
              'item_name': itemCtrl.text.trim(),
              'quantity': int.tryParse(qtyCtrl.text) ?? 1,
              'unit_price': double.tryParse(priceCtrl.text) ?? 0,
            },
          ],
        },
      );
      _toast('تم إرسال عرض السعر بنجاح وتساب احتساب ضريبة القيمة المضافة 15%.');
      await _loadAll();
    } on ApiException catch (e) {
      _toast(e.detailedMessage, error: true);
    }
  }

  // Screen 16: Product Returns & Inspection
  Widget _buildReturnsView() {
    if (_returns.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(24),
        children: const [
          AppEmptyState(
            icon: Icons.assignment_return_outlined,
            message: 'لا توجد طلبات استرجاع أو استبدال مسجلة على متجرك.',
          ),
        ],
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _returns.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, idx) {
        final r = _returns[idx];
        final id = (r['id'] as num).toInt();
        final status = r['status']?.toString() ?? 'requested';
        final items = _list(r['items']);

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(AppColors.hairlineBorder)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${r['return_number']} • طلب ${r['order_number'] ?? ''}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  VendorStatusBadge(status: status),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                  'سبب الاسترجاع: ${r['reason'] ?? r['reason_category'] ?? 'غير محدد'} — ${r['customer_notes'] ?? r['reason_details'] ?? ''}'),
              Text(
                  'المبلغ المطلوب استرداده: ${r['requested_refund_amount']} ر.س'),
              for (final item in items)
                Text(
                    '${item['product_name'] ?? 'منتج'} × ${item['quantity'] ?? 0}'),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: [
                  if (status == 'requested') ...[
                    ElevatedButton(
                      onPressed: () => _decideReturn(id, 'approve',
                          double.tryParse('${r['requested_refund_amount']}')),
                      child: const Text('قبول للاستلام والفحص'),
                    ),
                    OutlinedButton(
                      onPressed: () => _decideReturn(id, 'reject', null),
                      child: const Text('رفض'),
                    ),
                  ],
                  if (status == 'approved_by_vendor' ||
                      status == 'item_received' ||
                      status == 'inspected')
                    ElevatedButton.icon(
                      onPressed: () => _inspectReturn(id, items),
                      icon: const Icon(Icons.inventory_rounded, size: 17),
                      label: const Text('تسجيل نتيجة الفحص'),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _decideReturn(
      int id, String decision, double? requestedAmount) async {
    final details = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _ReturnDecisionDialog(
          reject: decision == 'reject', requestedAmount: requestedAmount),
    );
    if (!mounted || details == null) return;
    try {
      await _api.put('${AppConstants.vendorReturnsPath}/$id/decision',
          body: {'decision': decision, ...details});
      _toast('تم تسجيل قرار المرتجع.');
      if (mounted) await _loadAll();
    } on ApiException catch (e) {
      _toast(e.detailedMessage, error: true);
    } catch (_) {
      _toast('تعذر تسجيل القرار. حاول مرة أخرى.', error: true);
    }
  }

  Future<void> _inspectReturn(int id, List<Map<String, dynamic>> items) async {
    List<Map<String, dynamic>> locations = [];
    String? locationError;
    try {
      final response =
          await _api.get(AppConstants.vendorInventoryLocationsPath);
      locations = _list(response['data'])
          .where((location) =>
              location['is_active'] == true && location['id'] is num)
          .toList();
    } catch (_) {
      locationError = 'تعذر تحميل المواقع؛ لا يمكن إعادة المخزون حتى تحميلها.';
    }
    if (!mounted) return;
    final body = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _ReturnInspectionDialog(
          items: items, locations: locations, locationError: locationError),
    );
    if (!mounted || body == null) return;
    try {
      await _api.post('${AppConstants.vendorReturnsPath}/$id/inspect',
          body: body);
      _toast('تم تسجيل نتيجة الفحص.');
      if (mounted) await _loadAll();
    } on ApiException catch (e) {
      _toast(e.detailedMessage, error: true);
    } catch (_) {
      _toast('تعذر تسجيل الفحص. تحقق من النتيجة قبل إعادة المحاولة.',
          error: true);
    }
  }

  /// `/vendor/service-requests/{id}/quote` only accepts `quote_notes`; the
  /// technician details captured by the dialog are folded into that field so the
  /// vendor still hands the customer a complete quote.
  String _quoteNotes(String technician, String phone, String notes) {
    final parts = <String>[
      if (notes.isNotEmpty) notes,
      if (technician.isNotEmpty) 'الفني المسؤول: $technician',
      if (phone.isNotEmpty) 'هاتف الفني: $phone',
    ];
    return parts.isEmpty
        ? 'عرض سعر خدمة فنية يشمل الزيارة والفحص.'
        : parts.join(' • ');
  }

  /// Converts the dialog's `YYYY-MM-DD` validity date into the number of days
  /// Laravel's quotation endpoint expects (`validity_days`, 1..180).
  int _validityDays(String value) {
    final parsed = DateTime.tryParse(value);
    if (parsed == null) return 30;
    final days = parsed.difference(DateTime.now()).inDays;
    return days.clamp(1, 180);
  }
}

class _ReturnDecisionDialog extends StatefulWidget {
  const _ReturnDecisionDialog(
      {required this.reject, required this.requestedAmount});
  final bool reject;
  final double? requestedAmount;
  @override
  State<_ReturnDecisionDialog> createState() => _ReturnDecisionDialogState();
}

class _ReturnDecisionDialogState extends State<_ReturnDecisionDialog> {
  final _notes = TextEditingController();
  final _amount = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _notes.dispose();
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.reject ? 'سبب رفض المرتجع' : 'ملاحظات قبول المرتجع'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _notes,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'ملاحظاتك الفعلية'),
            ),
            if (!widget.reject) ...[
              Text(
                  'المبلغ المطلوب: ${widget.requestedAmount ?? 'غير متاح'} ر.س'),
              TextField(
                controller: _amount,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                    labelText: 'مبلغ الاسترداد المعتمد (يمكن إدخال صفر) *'),
              ),
            ],
            if (_error != null)
              Text(_error!, style: const TextStyle(color: Colors.red)),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إلغاء')),
          FilledButton(
            onPressed: () {
              final notes = _notes.text.trim();
              if (notes.length < 5) {
                setState(() => _error = 'اكتب خمسة أحرف على الأقل.');
                return;
              }
              double? amount;
              if (!widget.reject) {
                final raw = _amount.text.trim();
                amount = double.tryParse(raw);
                if (!RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(raw) ||
                    amount == null ||
                    widget.requestedAmount == null ||
                    amount > widget.requestedAmount!) {
                  setState(() => _error =
                      'أدخل مبلغاً بين صفر والمبلغ المطلوب، بمنزلتين عشريتين كحد أقصى.');
                  return;
                }
              }
              Navigator.pop(context, <String, dynamic>{
                'notes': notes,
                if (amount != null) 'approved_refund_amount': amount,
              });
            },
            child: const Text('تسجيل القرار'),
          ),
        ],
      );
}

class _ReturnInspectionDialog extends StatefulWidget {
  const _ReturnInspectionDialog(
      {required this.items, required this.locations, this.locationError});
  final List<Map<String, dynamic>> items;
  final List<Map<String, dynamic>> locations;
  final String? locationError;
  @override
  State<_ReturnInspectionDialog> createState() =>
      _ReturnInspectionDialogState();
}

class _ReturnInspectionDialogState extends State<_ReturnInspectionDialog> {
  final _notes = TextEditingController();
  final Map<int, String> _conditions = {};
  bool _restock = false;
  bool _requestRefund = false;
  int? _locationId;
  String? _error;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  void _submit() {
    final notes = _notes.text.trim();
    if (notes.length < 5) {
      setState(() => _error = 'اكتب نتيجة الفحص الفعلية، خمسة أحرف على الأقل.');
      return;
    }
    final ids =
        widget.items.map((item) => (item['id'] as num?)?.toInt()).toList();
    if (ids.isEmpty ||
        ids.any((id) => id == null || !_conditions.containsKey(id)) ||
        (_restock && _locationId == null)) {
      setState(() => _error = _restock
          ? 'اختر موقع الاستلام وحدد حالة كل صنف.'
          : 'حدد حالة كل صنف بعد فحصه.');
      return;
    }
    if (_restock && !_conditions.values.contains('saleable')) {
      setState(
          () => _error = 'لا توجد أصناف صالحة للبيع؛ أوقف خيار إعادة المخزون.');
      return;
    }
    Navigator.pop(context, <String, dynamic>{
      'inspection_notes': notes,
      'restock_items': _restock,
      'initiate_refund': _requestRefund,
      if (_restock) 'restock_location_id': _locationId,
      'item_conditions': [
        for (final id in ids) {'id': id, 'condition': _conditions[id]},
      ],
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('تسجيل فحص المرتجع'),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                    'سيُغلق المرتجع بعد تسجيل الفحص؛ اختر الآن ما إذا كنت ستعيد المخزون أو تطلب الاسترداد.'),
                TextField(
                    controller: _notes,
                    maxLines: 3,
                    decoration: const InputDecoration(
                        labelText: 'نتيجة الفحص الفعلية *')),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('إعادة أصناف صالحة للبيع للمخزون'),
                  value: _restock,
                  onChanged: (value) => setState(() => _restock = value),
                ),
                const Text(
                    'القرار ينطبق على كامل كمية كل صنف. للكميات المختلطة، أوقف العملية واطلب مراجعة.'),
                if (_restock) ...[
                  if (widget.locationError != null) Text(widget.locationError!),
                  if (widget.locations.isEmpty)
                    const Text('لا يوجد موقع استلام نشط متاح.'),
                  if (widget.locations.isNotEmpty)
                    DropdownButtonFormField<int>(
                      value: _locationId,
                      decoration: const InputDecoration(
                          labelText: 'موقع الاستلام الفعلي *'),
                      items: [
                        for (final location in widget.locations)
                          DropdownMenuItem<int>(
                              value: (location['id'] as num).toInt(),
                              child: Text('${location['name']}')),
                      ],
                      onChanged: (value) => setState(() => _locationId = value),
                    ),
                ],
                for (final item in widget.items)
                  if (item['id'] is num)
                    DropdownButtonFormField<String>(
                      value: _conditions[(item['id'] as num).toInt()],
                      decoration: InputDecoration(
                          labelText:
                              '${item['product_name'] ?? 'صنف'} × ${item['quantity'] ?? '?'}'),
                      items: const [
                        DropdownMenuItem(
                            value: 'saleable',
                            child: Text('صالح للبيع بعد الفحص')),
                        DropdownMenuItem(
                            value: 'damaged',
                            child: Text('تالف / غير صالح للبيع')),
                      ],
                      onChanged: (value) => setState(() {
                        if (value != null) {
                          _conditions[(item['id'] as num).toInt()] = value;
                        }
                      }),
                    ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('طلب استرداد للمراجعة المالية'),
                  subtitle: const Text(
                      'لا يُنفذ التحويل تلقائياً؛ يتطلب دفعة ناجحة ومبلغاً معتمداً.'),
                  value: _requestRefund,
                  onChanged: (value) => setState(() => _requestRefund = value),
                ),
                if (_error != null)
                  Text(_error!, style: const TextStyle(color: Colors.red)),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إلغاء')),
          FilledButton(onPressed: _submit, child: const Text('تسجيل الفحص')),
        ],
      );
}
