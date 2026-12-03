import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/theme/app_responsive.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_async_state.dart';
import '../../../core/widgets/aurex_labeled_field.dart';
import '../../../core/widgets/aurex_section_card.dart';
import '../../../core/widgets/delivery_status_badge.dart';
import '../../../models/delivery_model.dart';
import '../../../services/delivery_service.dart';
import '../../safety/screens/safety_center_screen.dart';
import '../../support/screens/support_center_screen.dart';
import '../../tracking/screens/delivery_map_screen.dart';

class DeliveryDetailsScreen extends StatefulWidget {
  const DeliveryDetailsScreen({
    super.key,
    required this.service,
    required this.deliveryId,
  });

  final DeliveryService service;
  final int deliveryId;

  @override
  State<DeliveryDetailsScreen> createState() => _DeliveryDetailsScreenState();
}

class _DeliveryDetailsScreenState extends State<DeliveryDetailsScreen> {
  DeliveryModel? _delivery;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  static const _transitions = <String, ({String next, String label, IconData icon})>{
    'assigned': (next: 'accepted', label: 'قبول المهمة', icon: Icons.thumb_up_alt_outlined),
    'accepted': (next: 'picking_up', label: 'التوجه للاستلام من المتجر', icon: Icons.storefront_outlined),
    'picking_up': (next: 'picked_up', label: 'تأكيد استلام الشحنة', icon: Icons.inventory_2_outlined),
    'picked_up': (next: 'out_for_delivery', label: 'بدء التوصيل للعميل', icon: Icons.local_shipping_outlined),
    'out_for_delivery': (next: 'arrived', label: 'تأكيد الوصول لموقع العميل', icon: Icons.location_on_outlined),
  };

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
      final item = await widget.service.delivery(widget.deliveryId);
      if (mounted) setState(() => _delivery = item);
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _advanceStatus(String nextStatus, {String? reason, String? notes}) async {
    setState(() => _busy = true);
    try {
      final updated = await widget.service.updateStatus(
        widget.deliveryId,
        nextStatus,
        reason: reason,
        notes: notes,
      );
      if (mounted) {
        setState(() => _delivery = updated);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم تحديث الحالة إلى: ${DeliveryStatusBadge.labelFor(updated.status)}')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openOtpConfirmSheet() async {
    final otpCtrl = TextEditingController();
    final recipientCtrl = TextEditingController(text: _delivery?.customerName ?? '');
    final notesCtrl = TextEditingController();
    List<int>? proofBytes;
    String? proofName;

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final bottomInset = MediaQuery.viewInsetsOf(ctx).bottom;
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, bottomInset + AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('تأكيد التسليم الآمن (OTP)', style: Theme.of(ctx).textTheme.titleLarge),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  'اطلب رمز التحقق المكوّن من 4 أرقام من العميل لإتمام التسليم وتوثيق المستحقات.',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.md),
                AurexLabeledField(
                  label: 'رمز التحقق OTP (4 أرقام)',
                  controller: otpCtrl,
                  hint: '••••',
                  maxLength: 4,
                  keyboardType: TextInputType.number,
                  prefixIcon: Icons.verified_user_outlined,
                ),
                const SizedBox(height: AppSpacing.sm),
                AurexLabeledField(
                  label: 'اسم المستلم',
                  controller: recipientCtrl,
                  hint: 'الاسم الكامل للمستلم',
                  prefixIcon: Icons.person_outline_rounded,
                ),
                const SizedBox(height: AppSpacing.sm),
                AurexLabeledField(
                  label: 'ملاحظات التسليم (اختياري)',
                  controller: notesCtrl,
                  hint: 'مثال: تم التسليم عند الاستقبال',
                  maxLines: 2,
                ),
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await FilePicker.platform.pickFiles(
                      type: FileType.image,
                      withData: true,
                    );
                    if (picked != null && picked.files.isNotEmpty) {
                      setSheetState(() {
                        proofBytes = picked.files.first.bytes;
                        proofName = picked.files.first.name;
                      });
                    }
                  },
                  icon: const Icon(Icons.camera_alt_outlined),
                  label: Text(proofName ?? 'إرفاق صورة إثبات التسليم (اختياري)'),
                ),
                const SizedBox(height: AppSpacing.md),
                ElevatedButton.icon(
                  onPressed: () {
                    if (otpCtrl.text.trim().length != 4) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(content: Text('يجب إدخال رمز تحقق مكوّن من 4 أرقام بالضبط.')),
                      );
                      return;
                    }
                    Navigator.of(ctx).pop(true);
                  },
                  icon: const Icon(Icons.check_circle_outline_rounded),
                  label: const Text('تأكيد وإغلاق التوصيلة'),
                ),
              ],
            ),
          );
        },
      ),
    );

    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final updated = await widget.service.confirmDelivery(
        widget.deliveryId,
        otp: otpCtrl.text.trim(),
        recipientName: recipientCtrl.text.trim(),
        notes: notesCtrl.text.trim(),
        proofImageBytes: proofBytes,
        proofImageName: proofName,
      );
      if (mounted) {
        setState(() => _delivery = updated);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تأكيد التسليم بنجاح وتسجيل مستحقاتك.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      otpCtrl.dispose();
      recipientCtrl.dispose();
      notesCtrl.dispose();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openFailDialog() async {
    String selectedReason = 'العميل لا يرد على الهاتف';
    final notesCtrl = TextEditingController();
    const reasons = [
      'العميل لا يرد على الهاتف',
      'العنوان غير دقيق أو غير مكتمل',
      'رفض العميل استلام الطلب',
      'تعذر الوصول بسبب عائق ميداني',
    ];

    final submit = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('الإبلاغ عن تعذر التسليم'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ...reasons.map(
                  (r) => RadioListTile<String>(
                    value: r,
                    groupValue: selectedReason,
                    contentPadding: EdgeInsets.zero,
                    title: Text(r, style: const TextStyle(fontSize: 13.5)),
                    onChanged: (v) => setDlg(() => selectedReason = v ?? r),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                AurexLabeledField(
                  label: 'تفاصيل إضافية',
                  controller: notesCtrl,
                  hint: 'وثّق محاولات التواصل أو الملاحظات الميدانية',
                  maxLines: 2,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('تأكيد تعذر التسليم')),
          ],
        ),
      ),
    );

    if (submit == true && mounted) {
      await _advanceStatus('failed', reason: selectedReason, notes: notesCtrl.text.trim());
    }
    notesCtrl.dispose();
  }

  Future<void> _copyText(String label, String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم نسخ $label: $value')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final item = _delivery;

    return Scaffold(
      appBar: AppBar(
        title: Text(item != null ? 'تفاصيل ${item.orderNumber}' : 'تفاصيل التوصيلة'),
        actions: [
          if (item != null)
            IconButton(
              tooltip: 'الخريطة الحية',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => DeliveryMapScreen(service: widget.service, delivery: item)),
              ),
              icon: const Icon(Icons.map_outlined),
            ),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const AppLoadingState(message: 'جارٍ تحميل تفاصيل التوصيلة...')
            : _error != null && item == null
                ? AppErrorState(message: _error!, onRetry: _load)
                : RefreshIndicator(
                    onRefresh: _load,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: ResponsiveContent(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // 1. Header Card
                            AurexSectionCard(
                              title: 'طلب ${item!.orderNumber}',
                              subtitle:
                                  'أجر التوصيل: ${item.deliveryFee.toStringAsFixed(2)} ر.س • ${item.itemsCount} أصناف',
                              trailing: DeliveryStatusBadge(status: item.status),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (item.isCashOnDelivery) ...[
                                    Container(
                                      padding: const EdgeInsets.all(AppSpacing.sm),
                                      decoration: BoxDecoration(
                                        color: tokens.warningSurface,
                                        borderRadius: BorderRadius.circular(AppSpacing.fieldRadius),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(Icons.payments_outlined, color: tokens.warning),
                                          const SizedBox(width: AppSpacing.xs),
                                          Expanded(
                                            child: Text(
                                              'الدفع عند الاستلام (COD): المبلغ المطلوب تحصيله ${item.orderTotal.toStringAsFixed(2)} ر.س',
                                              style: TextStyle(color: tokens.warning, fontWeight: FontWeight.w700),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: AppSpacing.sm),
                                  ],
                                  if (item.deliveryLatitude != null && item.deliveryLongitude != null) ...[
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(14),
                                      child: SizedBox(
                                        height: 150,
                                        child: FlutterMap(
                                          options: MapOptions(
                                            initialCenter: LatLng(item.deliveryLatitude!, item.deliveryLongitude!),
                                            initialZoom: 14,
                                            interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
                                          ),
                                          children: [
                                            TileLayer(
                                              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                              userAgentPackageName: 'com.aurexsafe.delivery',
                                            ),
                                            MarkerLayer(
                                              markers: [
                                                Marker(
                                                  point: LatLng(item.deliveryLatitude!, item.deliveryLongitude!),
                                                  width: 40,
                                                  height: 40,
                                                  child: const Icon(Icons.location_pin, color: Colors.red, size: 36),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: AppSpacing.sm),
                                  ],
                                  OutlinedButton.icon(
                                    onPressed: () => Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => DeliveryMapScreen(service: widget.service, delivery: item),
                                      ),
                                    ),
                                    icon: const Icon(Icons.navigation_outlined),
                                    label: const Text('فتح الخريطة الحية والتتبع'),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),

                            // 2. Pickup & Customer cards
                            AurexSectionCard(
                              title: 'بيانات العميل والاستلام',
                              child: Column(
                                children: [
                                  _InfoTile(
                                    icon: Icons.storefront_outlined,
                                    label: 'نقطة الاستلام (المتجر)',
                                    value: item.vendorName ?? 'متجر AurexSafe',
                                    subtitle: item.pickupAddress,
                                    trailing: item.vendorPhone != null
                                        ? IconButton(
                                            tooltip: 'نسخ رقم المتجر',
                                            onPressed: () => _copyText('رقم المتجر', item.vendorPhone!),
                                            icon: const Icon(Icons.copy_rounded, size: 18),
                                          )
                                        : null,
                                  ),
                                  const Divider(),
                                  _InfoTile(
                                    icon: Icons.person_pin_circle_outlined,
                                    label: 'العميل وعنوان التسليم',
                                    value: item.customerName,
                                    subtitle: item.deliveryAddress ?? 'غير محدد',
                                    trailing: item.customerPhone != null
                                        ? IconButton(
                                            tooltip: 'نسخ رقم العميل',
                                            onPressed: () => _copyText('رقم العميل', item.customerPhone!),
                                            icon: const Icon(Icons.phone_outlined, size: 18),
                                          )
                                        : null,
                                  ),
                                ],
                              ),
                            ),

                            // 3. Proof & Rating if delivered
                            if (item.proof != null) ...[
                              const SizedBox(height: AppSpacing.md),
                              AurexSectionCard(
                                title: 'إثبات التسليم الموثّق',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (item.proof!.recipientName != null)
                                      Text('المستلم: ${item.proof!.recipientName}'),
                                    if (item.proof!.notes != null && item.proof!.notes!.isNotEmpty)
                                      Text('ملاحظات: ${item.proof!.notes}'),
                                    if (item.proof!.deliveredAt != null)
                                      Text('وقت التسليم: ${item.proof!.deliveredAt}'),
                                  ],
                                ),
                              ),
                            ],

                            // 4. Status Timeline
                            if (item.statusLogs.isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.md),
                              AurexSectionCard(
                                title: 'الخط الزمني لحالة التوصيلة',
                                child: Column(
                                  children: item.statusLogs.map((log) {
                                    return Padding(
                                      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                                      child: Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Icon(Icons.check_circle_rounded, size: 18, color: tokens.success),
                                          const SizedBox(width: AppSpacing.xs),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  DeliveryStatusBadge.labelFor(log.toStatus),
                                                  style: Theme.of(context).textTheme.titleSmall,
                                                ),
                                                if (log.notes != null && log.notes!.isNotEmpty)
                                                  Text(log.notes!, style: Theme.of(context).textTheme.bodySmall),
                                                if (log.createdAt != null)
                                                  Text(
                                                    log.createdAt!,
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .labelSmall
                                                        ?.copyWith(color: tokens.mutedText),
                                                  ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                            ],

                            // 5. Primary Action Bar (Strict Server State Machine)
                            if (item.isActive) ...[
                              const SizedBox(height: AppSpacing.md),
                              if (item.status == 'arrived')
                                ElevatedButton.icon(
                                  onPressed: _busy ? null : _openOtpConfirmSheet,
                                  icon: const Icon(Icons.verified_user_outlined),
                                  label: const Text('تأكيد التسليم برمز OTP (4 أرقام)'),
                                )
                              else if (_transitions.containsKey(item.status))
                                ElevatedButton.icon(
                                  onPressed: _busy ? null : () => _advanceStatus(_transitions[item.status]!.next),
                                  icon: Icon(_transitions[item.status]!.icon),
                                  label: Text(_transitions[item.status]!.label),
                                ),
                              const SizedBox(height: AppSpacing.xs),
                              Row(
                                children: [
                                  if (item.status == 'out_for_delivery' || item.status == 'arrived') ...[
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: _busy ? null : _openFailDialog,
                                        icon: Icon(Icons.report_problem_outlined, color: tokens.danger),
                                        label: Text('تعذر التسليم', style: TextStyle(color: tokens.danger)),
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                  ],
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () => Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => DeliverySupportCenterScreen(service: widget.service),
                                        ),
                                      ),
                                      icon: const Icon(Icons.support_agent_outlined),
                                      label: const Text('الدعم الفني'),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              TextButton.icon(
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => DeliverySafetyCenterScreen(
                                      service: widget.service,
                                      activeDeliveryId: item.id,
                                    ),
                                  ),
                                ),
                                icon: Icon(Icons.health_and_safety_outlined, color: tokens.danger),
                                label: Text('الإبلاغ عن طارئ أو مشكلة سلامة', style: TextStyle(color: tokens.danger)),
                              ),
                            ],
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

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.icon,
    required this.label,
    required this.value,
    this.subtitle,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 22),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: tokens.mutedText)),
              const SizedBox(height: 2),
              Text(value, style: Theme.of(context).textTheme.titleSmall),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
              ],
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}
