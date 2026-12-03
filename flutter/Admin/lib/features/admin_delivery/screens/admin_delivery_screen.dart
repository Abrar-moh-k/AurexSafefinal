import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/widgets/app_async_state.dart';
import '../models/admin_delivery_models.dart';
import '../services/admin_delivery_service.dart';

class AdminDeliveryManagementScreen extends StatefulWidget {
  const AdminDeliveryManagementScreen({super.key, this.service});
  final AdminDeliveryService? service;

  @override
  State<AdminDeliveryManagementScreen> createState() => _AdminDeliveryManagementScreenState();
}

class _AdminDeliveryManagementScreenState extends State<AdminDeliveryManagementScreen> {
  late final AdminDeliveryService service;
  bool loading = true;
  bool assigning = false;
  String? error;
  List<AdminDeliveryModel> deliveries = <AdminDeliveryModel>[];
  List<AdminDeliveryDriverModel> drivers = <AdminDeliveryDriverModel>[];

  @override
  void initState() {
    super.initState();
    service = widget.service ?? AdminDeliveryService();
    load();
  }

  Future<void> load() async {
    if (mounted) {
      setState(() {
        loading = true;
        error = null;
      });
    }
    try {
      final result = await Future.wait([service.deliveries(), service.drivers()]);
      deliveries = result[0] as List<AdminDeliveryModel>;
      drivers = result[1] as List<AdminDeliveryDriverModel>;
    } catch (exception) {
      error = exception.toString();
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> assign(AdminDeliveryModel delivery) async {
    final available = drivers.where((driver) => driver.status == 'active' && driver.isAvailable).toList();
    if (available.isEmpty || delivery.orderId == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('لا يوجد مندوب نشط متاح أو لا يوجد رقم للطلب.')));
      return;
    }
    final selected = await showDialog<AdminDeliveryDriverModel>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('اختيار المندوب'),
        content: SizedBox(
          width: 420,
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: available.length,
            separatorBuilder: (_, __) => const Divider(),
            itemBuilder: (_, index) {
              final driver = available[index];
              return ListTile(
                minVerticalPadding: 10,
                leading: const CircleAvatar(
                    backgroundColor: Color(AppColors.softBackground),
                    child: Icon(Icons.delivery_dining, color: Color(AppColors.brandBurgundy))),
                title: Text(driver.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text(driver.phone ?? 'لا يوجد رقم هاتف'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.pop(context, driver),
              );
            },
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء'))],
      ),
    );
    if (selected == null || !mounted) return;
    setState(() => assigning = true);
    try {
      await service.assign(orderId: delivery.orderId!, driverId: selected.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم إسناد التوصيلة بنجاح.')));
      await load();
    } catch (exception) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(exception.toString())));
    } finally {
      if (mounted) setState(() => assigning = false);
    }
  }

    Future<void> toggleDriverStatus(
    AdminDeliveryDriverModel driver, {
    String? targetStatus,
  }) async {
    final nextStatus = targetStatus ?? (driver.status == 'active' ? 'suspended' : 'active');
    setState(() => assigning = true);
    try {
      await service.updateDriverStatus(driverId: driver.id, status: nextStatus);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            nextStatus == 'active'
                ? 'تم قبول وتنشيط حساب المندوب.'
                : (nextStatus == 'suspended' ? 'تم إيقاف حساب المندوب.' : 'تم تحديث حالة المندوب.'),
          ),
        ),
      );
      await load();
    } catch (exception) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(exception.toString())));
      }
    } finally {
      if (mounted) setState(() => assigning = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const AppLoadingState(message: 'جارٍ تحميل إدارة التوصيل...');
    if (error != null) return AppErrorState(message: error!, onRetry: load);
    final activeDrivers = drivers.where((driver) => driver.status == 'active').length;
    final availableDrivers = drivers.where((driver) => driver.status == 'active' && driver.isAvailable).length;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
            title: const Text('إدارة التوصيل والمندوبين'),
            actions: [IconButton(onPressed: load, tooltip: 'تحديث', icon: const Icon(Icons.refresh))]),
        body: RefreshIndicator(
          onRefresh: load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 30),
            children: [
              _SummaryHeader(
                  total: deliveries.length, activeDrivers: activeDrivers, availableDrivers: availableDrivers),
              const SizedBox(height: 18),
              _SectionTitle(title: 'المندوبون', icon: Icons.badge_outlined, trailing: '${drivers.length} حساب'),
              const SizedBox(height: 10),
              if (drivers.isEmpty)
                const _EmptyBox(message: 'لا توجد حسابات مندوبين بعد.')
              else
                ...drivers.map(
                  (driver) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _DriverCard(
                      driver: driver,
                      busy: assigning,
                      onToggleStatus: () => toggleDriverStatus(driver),
                  onSetStatus: (st) => toggleDriverStatus(driver, targetStatus: st),
                    ),
                  ),
                ),
              const SizedBox(height: 18),
              _SectionTitle(
                  title: 'مهام التوصيل', icon: Icons.local_shipping_outlined, trailing: '${deliveries.length} مهمة'),
              const SizedBox(height: 10),
              if (deliveries.isEmpty)
                const _EmptyBox(message: 'لا توجد مهام توصيل حاليًا.')
              else
                ...deliveries.map((item) {
                  final canAssign = item.status == 'unassigned' || item.status == 'assigned';
                  return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _DeliveryCard(
                          item: item, canAssign: canAssign, assigning: assigning, onAssign: () => assign(item)));
                }),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryHeader extends StatelessWidget {
  const _SummaryHeader({required this.total, required this.activeDrivers, required this.availableDrivers});
  final int total;
  final int activeDrivers;
  final int availableDrivers;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
          gradient: LinearGradient(
              colors: [scheme.primary, const Color(AppColors.vendorWine)],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft),
          borderRadius: BorderRadius.circular(20)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('مركز متابعة التوصيل',
            style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text('إدارة المهام والمندوبين من واجهة واحدة مرتبطة بالـBackend.',
            style: TextStyle(color: Colors.white.withOpacity(.82))),
        const SizedBox(height: 16),
        Row(children: [
          _SummaryMetric(label: 'المهام', value: '$total'),
          _SummaryMetric(label: 'مندوبون نشطون', value: '$activeDrivers'),
          _SummaryMetric(label: 'متاحون', value: '$availableDrivers')
        ]),
      ]),
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value, style: const TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.w800)),
        const SizedBox(height: 2),
        Text(label, style: TextStyle(color: Colors.white.withOpacity(.78), fontSize: 11))
      ]));
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.icon, required this.trailing});
  final String title;
  final IconData icon;
  final String trailing;
  @override
  Widget build(BuildContext context) => Row(children: [
        Icon(icon, color: const Color(AppColors.brandBurgundy)),
        const SizedBox(width: 8),
        Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const Spacer(),
        Text(trailing, style: const TextStyle(color: Color(AppColors.textSecondary)))
      ]);
}

class _DriverCard extends StatelessWidget {
  const _DriverCard({
    required this.driver,
    required this.busy,
    required this.onToggleStatus,
    this.onSetStatus,
  });

  final AdminDeliveryDriverModel driver;
  final bool busy;
  final VoidCallback onToggleStatus;
  final void Function(String status)? onSetStatus;

  @override
  Widget build(BuildContext context) {
    final isActive = driver.status == 'active';
    final statusColor = isActive
        ? const Color(AppColors.success)
        : const Color(AppColors.brandBurgundy);
    final statusLabel = isActive
        ? (driver.isAvailable ? 'نشط • متاح' : 'نشط')
        : 'غير نشط';

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: statusColor.withOpacity(.12),
              child: Icon(Icons.delivery_dining_outlined, color: statusColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    driver.name,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${driver.phone ?? 'لا يوجد رقم هاتف'} • $statusLabel',
                    style: Theme.of(context).textTheme.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                FilledButton.tonal(
                  onPressed: busy || isActive
                      ? null
                      : () => onSetStatus != null ? onSetStatus!('active') : onToggleStatus(),
                  child: const Text('قبول / تنشيط'),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: busy || !isActive
                      ? null
                      : () => onSetStatus != null ? onSetStatus!('suspended') : onToggleStatus(),
                  child: const Text('إيقاف'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DeliveryCard extends StatelessWidget {
  const _DeliveryCard({required this.item, required this.canAssign, required this.assigning, required this.onAssign});
  final AdminDeliveryModel item;
  final bool canAssign;
  final bool assigning;
  final VoidCallback onAssign;
  @override
  Widget build(BuildContext context) {
    final color = _statusColor(item.status);
    return Card(
        child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(color: color.withOpacity(.12), borderRadius: BorderRadius.circular(13)),
                    child: Icon(Icons.local_shipping_outlined, color: color)),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(item.orderNumber, style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text('العميل: ${item.customerName ?? 'غير متاح'}',
                      style: const TextStyle(color: Color(AppColors.textSecondary)))
                ])),
                _Badge(label: item.statusLabel, color: color)
              ]),
              const SizedBox(height: 12),
              Row(children: [
                const Icon(Icons.person_outline, size: 18, color: Color(AppColors.textSecondary)),
                const SizedBox(width: 6),
                Expanded(child: Text('المندوب: ${item.driverName ?? 'غير مسند'}')),
                if (canAssign)
                  OutlinedButton.icon(
                      onPressed: assigning ? null : onAssign,
                      icon: assigning
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.assignment_ind_outlined),
                      label: const Text('إسناد'))
              ])
            ])));
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.color});
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(color: color.withOpacity(.12), borderRadius: BorderRadius.circular(20)),
      child: Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w800)));
}

class _EmptyBox extends StatelessWidget {
  const _EmptyBox({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => Card(
      child: Padding(
          padding: const EdgeInsets.all(28),
          child: Center(
              child: Text(message,
                  textAlign: TextAlign.center, style: const TextStyle(color: Color(AppColors.textSecondary))))));
}

Color _statusColor(String status) => switch (status) {
      'delivered' => const Color(AppColors.success),
      'cancelled' || 'failed' || 'returned' => const Color(AppColors.error),
      'assigned' ||
      'accepted' ||
      'picking_up' ||
      'picked_up' ||
      'out_for_delivery' ||
      'arrived' =>
        const Color(AppColors.brandBurgundy),
      _ => const Color(AppColors.warmGold),
    };
