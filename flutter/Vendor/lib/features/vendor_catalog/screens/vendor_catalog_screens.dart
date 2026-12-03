import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../core/widgets/aurex_bottom_navigation.dart';
import '../../../core/widgets/app_async_state.dart';
import '../../../core/widgets/vendor_ui_kit.dart';
import '../../vendor_account/vendor_account.dart';
import '../../vendor_chatbot/vendor_chatbot.dart';
import '../../vendor_communication/vendor_communication.dart';
import '../../vendor_operations/vendor_operations.dart';
import '../../vendor_reports/vendor_reports.dart';
import '../controllers/vendor_catalog_controller.dart';
import '../models/vendor_catalog_models.dart';

class VendorDashboardScreen extends StatefulWidget {
  const VendorDashboardScreen({
    super.key,
    required this.controller,
    required this.onLogout,
  });

  final VendorCatalogController controller;
  final Future<void> Function() onLogout;

  @override
  State<VendorDashboardScreen> createState() => _VendorDashboardScreenState();
}

class _VendorDashboardScreenState extends State<VendorDashboardScreen> {
  int _navIndex = 0;
  int _catalogSubTab = 0;
  int _opsSubTab = 0;
  int _financeSubTab = 0;
  int _hubSubTab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.controller.loadInitial());
  }

  void _navigateTo({required int tab, int subTab = 0}) {
    setState(() {
      _navIndex = tab;
      if (tab == 1) _catalogSubTab = subTab;
      if (tab == 2) _opsSubTab = subTab;
      if (tab == 3) _financeSubTab = subTab;
      if (tab == 4) _hubSubTab = subTab;
    });
  }

  static const _destinations = <({String label, IconData icon, IconData activeIcon})>[
    (label: 'الرئيسية', icon: Icons.space_dashboard_outlined, activeIcon: Icons.space_dashboard_rounded),
    (label: 'الكتالوج والمخزون', icon: Icons.inventory_2_outlined, activeIcon: Icons.inventory_2_rounded),
    (label: 'العمليات والطلبات', icon: Icons.assignment_outlined, activeIcon: Icons.assignment_rounded),
    (label: 'المالية والتقارير', icon: Icons.account_balance_wallet_outlined, activeIcon: Icons.account_balance_wallet_rounded),
    (label: 'التواصل والمتجر', icon: Icons.hub_outlined, activeIcon: Icons.hub_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final screenW = MediaQuery.sizeOf(context).width;
    final isDesktop = screenW >= 960;

    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final storeTitle = widget.controller.dashboard?.storeName ?? 'بوابة التاجر التنفيذية';

        final activeBody = switch (_navIndex) {
          0 => _ExecutiveHomeView(
              controller: widget.controller,
              onNavigate: _navigateTo,
              onOpenAddProduct: () => _openProductForm(context),
              onOpenAddService: () => _openServiceForm(context),
            ),
          1 => _CatalogAndInventoryView(
              key: ValueKey('cat-$_catalogSubTab'),
              controller: widget.controller,
              initialSubTab: _catalogSubTab,
              onOpenProductForm: (item) => _openProductForm(context, existing: item),
              onOpenServiceForm: (item) => _openServiceForm(context, existing: item),
            ),
          2 => VendorOperationsTab(
              key: ValueKey('ops-$_opsSubTab'),
              initialSubTab: _opsSubTab,
            ),
          3 => VendorFinanceTab(
              key: ValueKey('fin-$_financeSubTab'),
              initialSubTab: _financeSubTab,
              onOpenKybBank: () => _navigateTo(tab: 4, subTab: 2),
            ),
          _ => _HubAndStoreView(
              key: ValueKey('hub-$_hubSubTab'),
              initialSubTab: _hubSubTab,
              onLogout: widget.onLogout,
            ),
        };

        return Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: const Color(AppColors.softLavender),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Image.asset(
                    AppConstants.logoAsset,
                    errorBuilder: (_, __, ___) =>
                        const Icon(Icons.shield_rounded, size: 20, color: Color(AppColors.electricViolet)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(storeTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
            actions: [
              IconButton(
                onPressed: () => _navigateTo(tab: 4, subTab: 1),
                tooltip: 'المساعد الذكي للأعمال',
                icon: const Icon(Icons.auto_awesome_rounded, color: Color(AppColors.electricViolet)),
              ),
              IconButton(
                onPressed: widget.controller.loadInitial,
                tooltip: 'مزامنة البيانات',
                icon: const Icon(Icons.refresh_rounded),
              ),
              IconButton(
                onPressed: widget.onLogout,
                tooltip: 'تسجيل الخروج',
                icon: const Icon(Icons.logout_rounded),
              ),
            ],
          ),
          body: isDesktop
              ? Row(
                  children: [
                    NavigationRail(
                      extended: screenW >= 1180,
                      selectedIndex: _navIndex,
                      onDestinationSelected: (idx) => setState(() => _navIndex = idx),
                      destinations: [
                        for (final d in _destinations)
                          NavigationRailDestination(
                            icon: Icon(d.icon),
                            selectedIcon: Icon(d.activeIcon),
                            label: Text(d.label),
                          ),
                      ],
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(child: activeBody),
                  ],
                )
              : activeBody,
          bottomNavigationBar: isDesktop
              ? null
              : AurexBottomNavigationBar(
                  // Centre = Operations & Orders, the vendor's most critical
                  // day-to-day operational destination.
                  centerIndex: 2,
                  selectedIndex: _navIndex,
                  onSelected: (idx) => _navigateTo(tab: idx),
                  destinations: _destinations,
                ),
        );
      },
    );
  }

  // Screen 8: Safety-Grade Product Form
  Future<void> _openProductForm(BuildContext context, {VendorProductItem? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final skuCtrl = TextEditingController(text: existing?.sku ?? '');
    final barcodeCtrl = TextEditingController(text: existing?.barcode ?? '');
    final brandCtrl = TextEditingController(text: existing?.brand ?? '');
    final modelCtrl = TextEditingController(text: existing?.modelNumber ?? '');
    final priceCtrl = TextEditingController(text: existing != null ? existing.price.toString() : '');
    final stockCtrl = TextEditingController(text: existing != null ? existing.stockQuantity.toString() : '10');
    final lowStockCtrl = TextEditingController(text: existing != null ? existing.lowStockThreshold.toString() : '5');
    final moqCtrl = TextEditingController(text: existing != null ? existing.minOrderQuantity.toString() : '1');
    final warrantyCtrl = TextEditingController(text: existing != null ? existing.warrantyMonths.toString() : '24');
    final descCtrl = TextEditingController(text: existing?.description ?? '');

    int? catId = existing?.categoryId ??
        (widget.controller.categories.isNotEmpty ? widget.controller.categories.first.id : null);
    String imageUrl = existing?.imageUrl ?? '';
    String datasheetUrl = existing?.datasheetUrl ?? '';
    String model3dUrl = existing?.model3dUrl ?? '';
    final selectedCerts = <String>{...(existing?.safetyCertifications ?? const <String>['SASO'])};

    const certOptions = <String>['SASO', 'الدفاع المدني', 'UL', 'FM', 'CE', 'ISO 9001'];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.viewInsetsOf(ctx).bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  existing == null ? 'إضافة منتج سلامة معتمد للكتالوج' : 'تعديل بيانات المنتج: ${existing.name}',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 14),
                if (widget.controller.categories.isNotEmpty) ...[
                  DropdownButtonFormField<int>(
                    value: catId,
                    decoration: const InputDecoration(labelText: 'فئة المنتج *'),
                    items: [
                      for (final c in widget.controller.categories)
                        DropdownMenuItem(value: c.id, child: Text(c.name)),
                    ],
                    onChanged: (v) => setModal(() => catId = v),
                  ),
                  const SizedBox(height: 10),
                ],
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'اسم المنتج الاحترافي *')),
                const SizedBox(height: 10),
                VendorResponsiveGrid(
                  mobileColumns: 2,
                  tabletColumns: 3,
                  desktopColumns: 3,
                  children: [
                    TextField(controller: skuCtrl, decoration: const InputDecoration(labelText: 'رمز الصنف SKU')),
                    TextField(controller: barcodeCtrl, decoration: const InputDecoration(labelText: 'الباركود')),
                    TextField(controller: brandCtrl, decoration: const InputDecoration(labelText: 'العلامة التجارية')),
                    TextField(
                      controller: priceCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'السعر (ر.س) *'),
                    ),
                    TextField(
                      controller: stockCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'الكمية بالمخزون *'),
                    ),
                    TextField(
                      controller: lowStockCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'حد تنبيه النفاد'),
                    ),
                    TextField(
                      controller: moqCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'الحد الأدنى للطلب'),
                    ),
                    TextField(
                      controller: warrantyCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'الضمان (أشهر)'),
                    ),
                    TextField(controller: modelCtrl, decoration: const InputDecoration(labelText: 'رقم الموديل')),
                  ],
                ),
                const SizedBox(height: 12),
                const Text('اعتمادات وشهادات السلامة:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final cert in certOptions)
                      FilterChip(
                        selected: selectedCerts.contains(cert),
                        onSelected: (sel) => setModal(() {
                          if (sel) {
                            selectedCerts.add(cert);
                          } else {
                            selectedCerts.remove(cert);
                          }
                        }),
                        label: Text(cert),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () async {
                        final r = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
                        if (r == null || r.files.isEmpty) return;
                        final f = r.files.first;
                        final url = await widget.controller.uploadFile(
                          filePath: f.path,
                          bytes: f.bytes,
                          fileName: f.name,
                        );
                        setModal(() => imageUrl = url);
                      },
                      icon: const Icon(Icons.photo_camera_outlined, size: 17),
                      label: Text(imageUrl.isNotEmpty ? 'تم رفع الصورة ✓' : 'صورة المنتج'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final r = await FilePicker.platform.pickFiles(
                          type: FileType.custom,
                          allowedExtensions: const ['pdf'],
                          withData: true,
                        );
                        if (r == null || r.files.isEmpty) return;
                        final f = r.files.first;
                        final url = await widget.controller.uploadFile(
                          filePath: f.path,
                          bytes: f.bytes,
                          fileName: f.name,
                        );
                        setModal(() => datasheetUrl = url);
                      },
                      icon: const Icon(Icons.picture_as_pdf_outlined, size: 17),
                      label: Text(datasheetUrl.isNotEmpty ? 'تم إرفاق Datasheet ✓' : 'كتيب المواصفات PDF'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final r = await FilePicker.platform.pickFiles(
                          type: FileType.custom,
                          allowedExtensions: const ['glb', 'gltf'],
                          withData: true,
                        );
                        if (r == null || r.files.isEmpty) return;
                        final f = r.files.first;
                        final url = await widget.controller.uploadFile(
                          filePath: f.path,
                          bytes: f.bytes,
                          fileName: f.name,
                        );
                        setModal(() => model3dUrl = url);
                      },
                      icon: const Icon(Icons.view_in_ar_rounded, size: 17),
                      label: Text(model3dUrl.isNotEmpty ? 'نموذج 3D مرفق ✓' : 'مجسّم 3D (GLB)'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'الوصف الفني ومجالات الاستخدام *'),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () async {
                    final err = await widget.controller.saveProduct(
                      id: existing?.id,
                      body: {
                        if (catId != null) 'category_id': catId,
                        'name': nameCtrl.text.trim(),
                        if (skuCtrl.text.trim().isNotEmpty) 'sku': skuCtrl.text.trim(),
                        if (barcodeCtrl.text.trim().isNotEmpty) 'barcode': barcodeCtrl.text.trim(),
                        if (brandCtrl.text.trim().isNotEmpty) 'brand': brandCtrl.text.trim(),
                        if (modelCtrl.text.trim().isNotEmpty) 'model_number': modelCtrl.text.trim(),
                        'price': double.tryParse(priceCtrl.text) ?? 0,
                        'stock_quantity': int.tryParse(stockCtrl.text) ?? 0,
                        'low_stock_threshold': int.tryParse(lowStockCtrl.text) ?? 5,
                        'min_order_quantity': int.tryParse(moqCtrl.text) ?? 1,
                        'warranty_months': int.tryParse(warrantyCtrl.text) ?? 0,
                        'safety_certifications': selectedCerts.toList(),
                        'description': descCtrl.text.trim(),
                        if (imageUrl.isNotEmpty) 'image_url': imageUrl,
                        if (datasheetUrl.isNotEmpty) 'datasheet_url': datasheetUrl,
                        if (model3dUrl.isNotEmpty) 'model_3d_url': model3dUrl,
                      },
                    );
                    if (!ctx.mounted) return;
                    if (err == null) {
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('تم حفظ المنتج وإرساله للمراجعة بنجاح.')),
                      );
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(err), backgroundColor: const Color(AppColors.error)),
                      );
                    }
                  },
                  child: const Text('حفظ واعتماد بيانات المنتج'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Screen 10: Technical Service Form
  Future<void> _openServiceForm(BuildContext context, {VendorServiceItem? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final priceCtrl = TextEditingController(text: existing != null ? existing.price.toString() : '');
    final durationCtrl =
        TextEditingController(text: existing != null ? existing.estimatedDurationHours.toString() : '3');
    final citiesCtrl = TextEditingController(
      text: existing != null && existing.coveredCities.isNotEmpty
          ? existing.coveredCities.join('، ')
          : 'الرياض، جدة',
    );
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    int? catId = existing?.categoryId ??
        (widget.controller.categories.isNotEmpty ? widget.controller.categories.first.id : null);
    String pricingType = existing?.pricingType ?? 'fixed';
    bool onsiteInspection = existing?.requiresOnsiteInspection ?? false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.viewInsetsOf(ctx).bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  existing == null ? 'إضافة خدمة هندسية / ميدانية جديدة' : 'تعديل الخدمة: ${existing.name}',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 14),
                if (widget.controller.categories.isNotEmpty) ...[
                  DropdownButtonFormField<int>(
                    value: catId,
                    decoration: const InputDecoration(labelText: 'تصنيف الخدمة *'),
                    items: [
                      for (final c in widget.controller.categories)
                        DropdownMenuItem(value: c.id, child: Text(c.name)),
                    ],
                    onChanged: (v) => setModal(() => catId = v),
                  ),
                  const SizedBox(height: 10),
                ],
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'عنوان الخدمة *')),
                const SizedBox(height: 10),
                VendorResponsiveGrid(
                  mobileColumns: 1,
                  tabletColumns: 3,
                  desktopColumns: 3,
                  children: [
                    DropdownButtonFormField<String>(
                      value: pricingType,
                      decoration: const InputDecoration(labelText: 'آلية التسعير'),
                      items: const [
                        DropdownMenuItem(value: 'fixed', child: Text('سعر ثابت')),
                        DropdownMenuItem(value: 'starting_from', child: Text('يبدأ من')),
                        DropdownMenuItem(value: 'inspection_required', child: Text('يحدد بعد المعاينة')),
                      ],
                      onChanged: (v) => setModal(() => pricingType = v ?? 'fixed'),
                    ),
                    TextField(
                      controller: priceCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'التكلفة التقديرية / الثابتة (ر.س) *'),
                    ),
                    TextField(
                      controller: durationCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'المدة التقديرية للتنفيذ (ساعات)'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: citiesCtrl,
                  decoration: const InputDecoration(labelText: 'المدن المشمولة بالتغطية الميدانية'),
                ),
                SwitchListTile(
                  value: onsiteInspection,
                  onChanged: (v) => setModal(() => onsiteInspection = v),
                  title: const Text('تتطلب زيارة معاينة ميدانية مسبقة للموقع'),
                ),
                TextField(
                  controller: descCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'نطاق العمل ومخرجات التقرير الفني *'),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () async {
                    final cities = citiesCtrl.text
                        .split(RegExp(r'[،,]'))
                        .map((s) => s.trim())
                        .where((s) => s.isNotEmpty)
                        .toList();
                    final err = await widget.controller.saveService(
                      id: existing?.id,
                      body: {
                        if (catId != null) 'category_id': catId,
                        'name': nameCtrl.text.trim(),
                        'pricing_type': pricingType,
                        'price': double.tryParse(priceCtrl.text) ?? 0,
                        'estimated_duration_hours': int.tryParse(durationCtrl.text) ?? 2,
                        'requires_onsite_inspection': onsiteInspection,
                        'covered_cities': cities,
                        'description': descCtrl.text.trim(),
                        'availability_status': existing?.availabilityStatus ?? 'available',
                      },
                    );
                    if (!ctx.mounted) return;
                    if (err == null) {
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('تم حفظ الخدمة بنجاح.')),
                      );
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(err), backgroundColor: const Color(AppColors.error)),
                      );
                    }
                  },
                  child: const Text('حفظ الخدمة الميدانية'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Screen 6: Executive Command Center
class _ExecutiveHomeView extends StatelessWidget {
  const _ExecutiveHomeView({
    required this.controller,
    required this.onNavigate,
    required this.onOpenAddProduct,
    required this.onOpenAddService,
  });

  final VendorCatalogController controller;
  final void Function({required int tab, int subTab}) onNavigate;
  final VoidCallback onOpenAddProduct;
  final VoidCallback onOpenAddService;

  @override
  Widget build(BuildContext context) {
    if (controller.isLoading && controller.dashboard == null) {
      return const AppLoadingState(message: 'جارٍ تجهيز غرفة القيادة التنفيذية للمتجر...');
    }
    if (controller.errorMessage != null && controller.dashboard == null) {
      return AppErrorState(message: controller.errorMessage!, onRetry: controller.loadInitial);
    }

    final dash = controller.dashboard;
    final kpis = dash?.kpis ?? <String, dynamic>{};
    final wallet = dash?.wallet ?? <String, dynamic>{};
    final alerts = dash?.alerts ?? const <Map<String, dynamic>>[];

    return RefreshIndicator(
      onRefresh: controller.loadInitial,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          VendorExecutiveHeader(
            badgeText: 'غرفة القيادة التنفيذية • Merchant Command Center',
            title: dash?.storeName ?? 'متجرك في AurexSafe',
            subtitle: 'متابعة لحظية للمبيعات، الأرصدة المتاحة، المخزون، طلبات التوريد، والمهام الميدانية.',
            trailing: VendorStatusBadge(status: dash?.onboardingStatus ?? 'active'),
            bottom: Wrap(
              spacing: 18,
              runSpacing: 10,
              children: [
                _heroMetric('الرصيد المتاح للسحب', '${wallet['available_balance'] ?? wallet['balance'] ?? 0} ر.س'),
                _heroMetric('مبيعات الشهر', '${kpis['month_revenue'] ?? kpis['sales_total'] ?? 0} ر.س'),
                _heroMetric('مبيعات اليوم', '${kpis['today_revenue'] ?? 0} ر.س'),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Quick Actions Bar
          VendorSectionCard(
            title: 'إجراءات تنفيذية سريعة',
            padding: const EdgeInsets.all(14),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  onPressed: onOpenAddProduct,
                  icon: const Icon(Icons.add_box_outlined, size: 18),
                  label: const Text('إضافة منتج'),
                ),
                FilledButton.icon(
                  onPressed: onOpenAddService,
                  icon: const Icon(Icons.handyman_outlined, size: 18),
                  label: const Text('إضافة خدمة'),
                ),
                OutlinedButton.icon(
                  onPressed: () => onNavigate(tab: 1, subTab: 2),
                  icon: const Icon(Icons.warehouse_outlined, size: 18),
                  label: const Text('جرد المخزون'),
                ),
                OutlinedButton.icon(
                  onPressed: () => onNavigate(tab: 2, subTab: 2),
                  icon: const Icon(Icons.request_quote_outlined, size: 18),
                  label: const Text('عروض الأسعار RFQ'),
                ),
                OutlinedButton.icon(
                  onPressed: () => onNavigate(tab: 3, subTab: 0),
                  icon: const Icon(Icons.account_balance_wallet_outlined, size: 18),
                  label: const Text('سحب الأرباح'),
                ),
              ],
            ),
          ),
          if (alerts.isNotEmpty) ...[
            const SizedBox(height: 14),
            for (final alert in alerts) ...[
              VendorAlertBanner(
                severity: alert['severity']?.toString() ?? 'warning',
                title: alert['title']?.toString() ?? 'تنبيه تشغيلي',
                message: alert['message']?.toString() ?? '',
              ),
              const SizedBox(height: 8),
            ],
          ],
          const SizedBox(height: 10),
          VendorResponsiveGrid(
            smallMobileColumns: 1,
            mobileColumns: 2,
            tabletColumns: 4,
            desktopColumns: 4,
            children: [
              VendorKpiCard(
                label: 'طلبات بانتظار الإجراء',
                value: '${kpis['pending_orders'] ?? kpis['orders_pending'] ?? 0}',
                subtitle: 'إجمالي الطلبات: ${kpis['orders_total'] ?? 0}',
                icon: Icons.shopping_bag_outlined,
                onTap: () => onNavigate(tab: 2, subTab: 0),
              ),
              VendorKpiCard(
                label: 'طلبات خدمات نشطة',
                value: '${kpis['active_service_requests'] ?? kpis['service_requests_total'] ?? 0}',
                icon: Icons.engineering_outlined,
                accentColor: const Color(AppColors.executiveNavy),
                onTap: () => onNavigate(tab: 2, subTab: 1),
              ),
              VendorKpiCard(
                label: 'تنبيهات نقص المخزون',
                value: '${kpis['low_stock_products'] ?? 0}',
                subtitle: 'نافد: ${kpis['out_of_stock_products'] ?? 0}',
                icon: Icons.warning_amber_rounded,
                accentColor: const Color(AppColors.warning),
                onTap: () => onNavigate(tab: 1, subTab: 2),
              ),
              VendorKpiCard(
                label: 'فرص تسعير مفتوحة (RFQ)',
                value: '${kpis['open_rfqs'] ?? 0}',
                subtitle: 'مرتجعات معلقة: ${kpis['pending_returns'] ?? 0}',
                icon: Icons.request_quote_outlined,
                accentColor: const Color(AppColors.success),
                onTap: () => onNavigate(tab: 2, subTab: 2),
              ),
            ],
          ),
          const SizedBox(height: 16),
          VendorResponsiveGrid(
            mobileColumns: 1,
            tabletColumns: 2,
            desktopColumns: 2,
            children: [
              VendorSectionCard(
                title: 'أحدث طلبات المنتجات',
                trailing: TextButton(
                  onPressed: () => onNavigate(tab: 2, subTab: 0),
                  child: const Text('عرض الكل'),
                ),
                child: (dash?.recentOrders.isEmpty ?? true)
                    ? const Text('لا توجد طلبات حديثة.')
                    : Column(
                        children: [
                          for (final o in dash!.recentOrders)
                            ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                o['order_number']?.toString() ?? '',
                                style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700),
                              ),
                              subtitle: Text('${o['customer_name'] ?? 'عميل'} • ${o['vendor_total'] ?? o['total'] ?? 0} ر.س'),
                              trailing: VendorStatusBadge(status: o['status']?.toString() ?? 'pending'),
                            ),
                        ],
                      ),
              ),
              VendorSectionCard(
                title: 'أحدث طلبات الخدمات الميدانية',
                trailing: TextButton(
                  onPressed: () => onNavigate(tab: 2, subTab: 1),
                  child: const Text('عرض الكل'),
                ),
                child: (dash?.recentServiceRequests.isEmpty ?? true)
                    ? const Text('لا توجد طلبات خدمات حديثة.')
                    : Column(
                        children: [
                          for (final sr in dash!.recentServiceRequests)
                            ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                '${sr['request_number'] ?? ''} • ${sr['service_name'] ?? ''}',
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                              trailing: VendorStatusBadge(
                                status: sr['request_status']?.toString() ?? sr['status']?.toString() ?? 'pending',
                              ),
                            ),
                        ],
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _heroMetric(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11.5)),
        Text(
          value,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontFamilyFallback: ['Cairo'],
            color: Colors.white,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

// Screens 7–11: Catalog & Multi-Location Inventory
class _CatalogAndInventoryView extends StatefulWidget {
  const _CatalogAndInventoryView({
    super.key,
    required this.controller,
    required this.initialSubTab,
    required this.onOpenProductForm,
    required this.onOpenServiceForm,
  });

  final VendorCatalogController controller;
  final int initialSubTab;
  final void Function(VendorProductItem?) onOpenProductForm;
  final void Function(VendorServiceItem?) onOpenServiceForm;

  @override
  State<_CatalogAndInventoryView> createState() => _CatalogAndInventoryViewState();
}

class _CatalogAndInventoryViewState extends State<_CatalogAndInventoryView> {
  late int _subTab = widget.initialSubTab;
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (_subTab == 2) {
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.controller.loadInventory());
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      ChoiceChip(
                        selected: _subTab == 0,
                        onSelected: (_) => setState(() => _subTab = 0),
                        label: Text('المنتجات (${widget.controller.products.length})'),
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        selected: _subTab == 1,
                        onSelected: (_) => setState(() => _subTab = 1),
                        label: Text('الخدمات (${widget.controller.services.length})'),
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        selected: _subTab == 2,
                        onSelected: (_) {
                          setState(() => _subTab = 2);
                          widget.controller.loadInventory();
                        },
                        label: const Text('المخزون والمستودعات'),
                      ),
                    ],
                  ),
                ),
              ),
              if (_subTab == 0)
                ElevatedButton.icon(
                  onPressed: () => widget.onOpenProductForm(null),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('منتج'),
                ),
              if (_subTab == 1)
                ElevatedButton.icon(
                  onPressed: () => widget.onOpenServiceForm(null),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('خدمة'),
                ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: switch (_subTab) {
            0 => _buildProductsList(),
            1 => _buildServicesList(),
            _ => _buildInventoryLedger(),
          },
        ),
      ],
    );
  }

  Widget _buildProductsList() {
    final items = widget.controller.products;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: _searchCtrl,
          onSubmitted: (q) => widget.controller.refreshProducts(search: q),
          decoration: InputDecoration(
            hintText: 'ابحث بالاسم أو رمز الصنف SKU أو العلامة التجارية...',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: IconButton(
              onPressed: () => widget.controller.refreshProducts(search: _searchCtrl.text),
              icon: const Icon(Icons.tune_rounded),
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (items.isEmpty)
          AppEmptyState(
            icon: Icons.inventory_2_outlined,
            message: 'لا توجد منتجات مسجلة في كتالوج متجرك بعد.',
            actionLabel: 'إضافة أول منتج سلامة',
            onAction: () => widget.onOpenProductForm(null),
          )
        else
          for (final p in items) ...[
            Container(
              padding: const EdgeInsets.all(15),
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
                        child: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                      ),
                      VendorStatusBadge(status: p.status),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'الفئة: ${p.categoryName} • السعر: ${p.price} ر.س • المتاح: ${p.availableQuantity} ${p.sku.isNotEmpty ? "• SKU: ${p.sku}" : ""}',
                    style: const TextStyle(fontSize: 12.5, color: Color(AppColors.textSecondary)),
                  ),
                  if (p.safetyCertifications.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final c in p.safetyCertifications)
                          Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text(c, style: const TextStyle(fontSize: 11)),
                          ),
                      ],
                    ),
                  ],
                  if (p.statusReason.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'ملاحظة المراجعة: ${p.statusReason}',
                      style: const TextStyle(color: Color(AppColors.error), fontSize: 12),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => widget.onOpenProductForm(p),
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        label: const Text('تعديل'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => widget.controller.duplicateProduct(p.id),
                        icon: const Icon(Icons.copy_outlined, size: 16),
                        label: const Text('استنساخ'),
                      ),
                      if (p.status == 'approved' || p.status == 'hidden')
                        OutlinedButton(
                          onPressed: () => widget.controller.toggleProductVisibility(p.id, p.isHidden),
                          child: Text(p.isHidden ? 'إظهار بالمتجر' : 'إخفاء مؤقت'),
                        ),
                      TextButton(
                        onPressed: () => widget.controller.deleteProduct(p.id),
                        child: const Text('حذف', style: TextStyle(color: Color(AppColors.error))),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }

  Widget _buildServicesList() {
    final items = widget.controller.services;
    if (items.isEmpty) {
      return AppEmptyState(
        icon: Icons.handyman_outlined,
        message: 'لم تقم بإضافة خدمات هندسية أو ميدانية بعد.',
        actionLabel: 'إضافة خدمة جديدة',
        onAction: () => widget.onOpenServiceForm(null),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, idx) {
        final s = items[idx];
        return Container(
          padding: const EdgeInsets.all(15),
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
                  Expanded(child: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5))),
                  VendorStatusBadge(status: s.status),
                  const SizedBox(width: 6),
                  VendorStatusBadge(status: s.availabilityStatus),
                ],
              ),
              const SizedBox(height: 5),
              Text('${s.categoryName} • ${s.price} ر.س • المدة التقديرية: ${s.estimatedDurationHours} ساعات'),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => widget.onOpenServiceForm(s),
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('تعديل'),
                  ),
                  OutlinedButton(
                    onPressed: () => widget.controller.updateServiceAvailability(
                      s.id,
                      s.availabilityStatus == 'available' ? 'busy' : 'available',
                    ),
                    child: Text(s.availabilityStatus == 'available' ? 'تحويل إلى مشغول' : 'تحويل إلى متاح'),
                  ),
                  TextButton(
                    onPressed: () => widget.controller.deleteService(s.id),
                    child: const Text('حذف', style: TextStyle(color: Color(AppColors.error))),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  // Screen 11: Multi-Location Inventory & Stock Ledger
  Widget _buildInventoryLedger() {
    final summary = widget.controller.inventorySummary;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ElevatedButton.icon(
              onPressed: _openNewWarehouseDialog,
              icon: const Icon(Icons.add_home_work_outlined, size: 18),
              label: const Text('إضافة مستودع / فرع'),
            ),
            OutlinedButton.icon(
              onPressed: () async {
                final csv = await widget.controller.exportCsv();
                await Clipboard.setData(ClipboardData(text: csv));
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('تم تصدير جرد المخزون CSV ونسخه للحافظة.')),
                  );
                }
              },
              icon: const Icon(Icons.download_rounded, size: 18),
              label: const Text('تصدير CSV'),
            ),
            OutlinedButton.icon(
              onPressed: () async {
                final res = await FilePicker.platform.pickFiles(
                  type: FileType.custom,
                  allowedExtensions: const ['csv', 'txt'],
                  withData: true,
                );
                if (res == null || res.files.isEmpty) return;
                final f = res.files.first;
                try {
                  final result = await widget.controller.importCsv(filePath: f.path, bytes: f.bytes, fileName: f.name);
                  if (!mounted) return;
                  final data = result['data'];
                  final count = data is Map ? data['updated_count'] : null;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('تم استيراد ${count ?? 0} صنف.')),
                  );
                } on ApiException catch (error) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(error.detailedMessage), backgroundColor: const Color(AppColors.error)),
                  );
                }
              },
              icon: const Icon(Icons.upload_file_rounded, size: 18),
              label: const Text('استيراد جرد CSV'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        VendorResponsiveGrid(
          smallMobileColumns: 1,
          mobileColumns: 3,
          tabletColumns: 3,
          desktopColumns: 3,
          children: [
            VendorKpiCard(
              label: 'إجمالي الأصناف المسجلة',
              value: '${summary['total_skus'] ?? widget.controller.products.length}',
              icon: Icons.qr_code_2_rounded,
            ),
            VendorKpiCard(
              label: 'أصناف منخفضة المخزون',
              value: '${summary['low_stock_count'] ?? 0}',
              icon: Icons.warning_amber_rounded,
              accentColor: const Color(AppColors.warning),
            ),
            VendorKpiCard(
              label: 'المستودعات النشطة',
              value: '${widget.controller.locations.length}',
              icon: Icons.warehouse_outlined,
              accentColor: const Color(AppColors.executiveNavy),
            ),
          ],
        ),
        const SizedBox(height: 16),
        VendorSectionCard(
          title: 'أرصدة الأصناف والتسوية الفورية',
          child: Column(
            children: [
              for (final p in widget.controller.products)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('المتوفر: ${p.availableQuantity} • المحجوز: ${p.reservedQuantity} • الحد الأدنى: ${p.lowStockThreshold}'),
                  trailing: OutlinedButton.icon(
                    onPressed: () => _openStockAdjustDialog(p),
                    icon: const Icon(Icons.tune_rounded, size: 16),
                    label: const Text('تسوية الرصيد'),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        VendorSectionCard(
          title: 'سجل حركات المخزون التدقيقي (Stock Ledger)',
          child: widget.controller.movements.isEmpty
              ? const Text('لا توجد حركات مخزنية مسجلة بعد.')
              : Column(
                  children: [
                    for (final m in widget.controller.movements.take(15))
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text('${m.productName} (${m.locationName})'),
                        subtitle: Text('${m.movementType} • ${m.reason}'),
                        trailing: Text(
                          '${m.quantityDelta > 0 ? "+" : ""}${m.quantityDelta} → ${m.quantityAfter}',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.w700,
                            color: m.quantityDelta >= 0
                                ? const Color(AppColors.success)
                                : const Color(AppColors.error),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Future<void> _openNewWarehouseDialog() async {
    final nameCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    final cityCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إضافة موقع تخزين / مستودع جديد'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'اسم المستودع *')),
            const SizedBox(height: 10),
            TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: 'رمز المستودع (مثال RYD-01) *')),
            const SizedBox(height: 10),
            TextField(controller: cityCtrl, decoration: const InputDecoration(labelText: 'المدينة *')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('إنشاء المستودع')),
        ],
      ),
    );
    if (ok == true) {
      final error = await widget.controller.createWarehouse({
        'name': nameCtrl.text.trim(),
        'code': codeCtrl.text.trim(),
        'type': 'warehouse',
        'city': cityCtrl.text.trim(),
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(error ?? 'تم إنشاء المستودع.'),
        backgroundColor: error == null ? null : const Color(AppColors.error),
      ));
    }
  }

  Future<void> _openStockAdjustDialog(VendorProductItem p) async {
    final deltaCtrl = TextEditingController(text: '5');
    final reasonCtrl = TextEditingController(text: 'توريد دفعة مخزنية جديدة');
    String movementType = 'restock';
    int? locId = widget.controller.locations.isNotEmpty ? widget.controller.locations.first.id : null;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => AlertDialog(
          title: Text('تسوية مخزون: ${p.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.controller.locations.isNotEmpty) ...[
                DropdownButtonFormField<int>(
                  value: locId,
                  decoration: const InputDecoration(labelText: 'المستودع'),
                  items: [
                    for (final l in widget.controller.locations)
                      DropdownMenuItem(value: l.id, child: Text(l.name)),
                  ],
                  onChanged: (v) => setModal(() => locId = v),
                ),
                const SizedBox(height: 10),
              ],
              DropdownButtonFormField<String>(
                value: movementType,
                decoration: const InputDecoration(labelText: 'نوع الحركة المخزنية'),
                items: const [
                  DropdownMenuItem(value: 'restock', child: Text('تغذية وتوريد مخزون (+)')),
                  DropdownMenuItem(value: 'manual_adjustment', child: Text('تسوية جرد (+/-)')),
                  DropdownMenuItem(value: 'damage_writeoff', child: Text('إتلاف / تالف (-)')),
                ],
                onChanged: (v) => setModal(() => movementType = v ?? 'restock'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: deltaCtrl,
                keyboardType: const TextInputType.numberWithOptions(signed: true),
                decoration: const InputDecoration(labelText: 'فرق الكمية (+ للزيادة أو - للنقصان) *'),
              ),
              const SizedBox(height: 10),
              TextField(controller: reasonCtrl, decoration: const InputDecoration(labelText: 'سبب التسوية للتدقيق *')),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('اعتماد القيد المخزني')),
          ],
        ),
      ),
    );
    if (ok == true) {
      final error = await widget.controller.adjustStock({
        'product_id': p.id,
        if (locId != null) 'location_id': locId,
        'delta': int.tryParse(deltaCtrl.text) ?? 0,
        'movement_type': movementType,
        'reason': reasonCtrl.text.trim(),
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(error ?? 'تمت تسوية المخزون.'),
        backgroundColor: error == null ? null : const Color(AppColors.error),
      ));
    }
  }
}

// Tab 4: Communication, AI Copilot & Storefront Hub (Screens 19, 20, 21)
class _HubAndStoreView extends StatefulWidget {
  const _HubAndStoreView({
    super.key,
    required this.initialSubTab,
    required this.onLogout,
  });

  final int initialSubTab;
  final Future<void> Function() onLogout;

  @override
  State<_HubAndStoreView> createState() => _HubAndStoreViewState();
}

class _HubAndStoreViewState extends State<_HubAndStoreView> {
  late int _subTab = widget.initialSubTab;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                ChoiceChip(
                  selected: _subTab == 0,
                  onSelected: (_) => setState(() => _subTab = 0),
                  avatar: const Icon(Icons.forum_outlined, size: 17),
                  label: const Text('الرسائل والإشعارات'),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  selected: _subTab == 1,
                  onSelected: (_) => setState(() => _subTab = 1),
                  avatar: const Icon(Icons.auto_awesome_rounded, size: 17),
                  label: const Text('المساعد الذكي والدعم'),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  selected: _subTab == 2,
                  onSelected: (_) => setState(() => _subTab = 2),
                  avatar: const Icon(Icons.storefront_outlined, size: 17),
                  label: const Text('المتجر والتوثيق (KYB)'),
                ),
              ],
            ),
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: switch (_subTab) {
            0 => const VendorCommunicationScreen(embedded: true),
            1 => const VendorChatbotScreen(embedded: true),
            _ => VendorAccountScreen(embedded: true, onLogout: widget.onLogout),
          },
        ),
      ],
    );
  }
}
