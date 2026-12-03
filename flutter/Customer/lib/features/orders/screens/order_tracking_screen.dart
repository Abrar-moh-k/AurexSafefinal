import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/routes/app_routes.dart';
import '../controllers/order_tracking_controller.dart';
import '../models/order_model.dart';

import '../../../core/localization/app_localizations.dart';

class OrderTrackingScreen extends StatefulWidget {
  const OrderTrackingScreen({super.key, required this.orderId, this.controller});

  final int orderId;
  final OrderTrackingController? controller;

  @override
  State<OrderTrackingScreen> createState() => _OrderTrackingScreenState();
}

class _OrderTrackingScreenState extends State<OrderTrackingScreen> {
  late final OrderTrackingController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? OrderTrackingController(orderId: widget.orderId);
    _ownsController = widget.controller == null;
    WidgetsBinding.instance.addPostFrameCallback((_) => _controller.load());
  }

  @override
  void dispose() {
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => Scaffold(
        backgroundColor: const Color(0xFFF8F9FA),
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 19, color: Color(0xFF111111)),
          ),
          title: Text(
            AppLocalizations.translate("تتبع الطلب"),
            style: const TextStyle(
                fontFamily: 'Poppins', fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF111111)),
          ),
          actions: [
            IconButton(
              tooltip: AppLocalizations.translate("تحديث الحالة"),
              onPressed: _controller.isRefreshing ? null : _controller.refreshStatus,
              icon: _controller.isRefreshing
                  ? const SizedBox(
                      width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFE85D04)))
                  : const Icon(Icons.refresh_rounded, color: Color(0xFFE85D04)),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: _buildBody(context),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_controller.isLoading && _controller.order == null) {
      return const Center(child: CircularProgressIndicator(color: Color(0xFFE85D04)));
    }
    if (_controller.order == null) {
      return _ErrorState(message: _controller.errorMessage ?? 'تعذر تحميل تفاصيل الطلب.', onRetry: _controller.load);
    }

    final order = _controller.order!;
    return Directionality(
      textDirection: Directionality.of(context),
      child: RefreshIndicator(
        color: const Color(0xFFE85D04),
        onRefresh: _controller.refreshStatus,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 34),
          children: [
            _OrderHeader(order: order),
            const SizedBox(height: 14),
            _StatusTimeline(steps: order.statusSteps),
            const SizedBox(height: 14),
            _OrderInfoCard(order: order),
            const SizedBox(height: 14),
            _AddressCard(address: order.deliveryAddress),
            const SizedBox(height: 14),
            _ProductsCard(order: order),
            const SizedBox(height: 14),
            _VendorCard(
                order: order,
                onChat: () => Navigator.of(context).pushNamed(AppRoutes.chat, arguments: {'orderId': order.id})),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context)
                  .pushNamed(AppRoutes.complaint, arguments: {'orderId': order.id, 'orderNumber': order.orderNumber}),
              icon: const Icon(Icons.report_problem_outlined),
              label: Text(AppLocalizations.translate("تقديم شكوى حول الطلب"),
                  style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700)),
              style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red,
                  side: const BorderSide(color: Colors.red, width: 1.5),
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
            ),
            if (_controller.errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(_controller.errorMessage!,
                  textAlign: TextAlign.center, style: const TextStyle(color: Colors.red, fontFamily: 'Poppins')),
            ],
          ],
        ),
      ),
    );
  }
}

class _OrderHeader extends StatelessWidget {
  const _OrderHeader({required this.order});
  final OrderModel order;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF111111),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('رقم الطلب', style: TextStyle(color: Color(0xFF9CA3AF), fontSize: 12, fontFamily: 'Poppins')),
          const SizedBox(height: 4),
          Text('#${order.orderNumber}',
              style: const TextStyle(
                  color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800, fontFamily: 'Poppins')),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: const Color(0xFFE85D04), borderRadius: BorderRadius.circular(10)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.local_shipping_outlined, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Text(order.statusLabel,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontFamily: 'Poppins'))
            ]),
          ),
        ],
      ),
    );
  }
}

class _StatusTimeline extends StatelessWidget {
  const _StatusTimeline({required this.steps});
  final List<OrderStatusStep> steps;

  @override
  Widget build(BuildContext context) {
    return _CardSection(
      title: AppLocalizations.translate("مراحل الطلب"),
      icon: Icons.route_outlined,
      child: Column(
        children: steps.asMap().entries.map((entry) {
          final index = entry.key;
          final step = entry.value;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(children: [
                Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: step.completed || step.current ? const Color(0xFFE85D04) : const Color(0xFFE5E7EB)),
                    child: Icon(step.completed ? Icons.check_rounded : Icons.circle,
                        size: step.completed ? 16 : 8,
                        color: step.completed || step.current ? Colors.white : const Color(0xFF777777))),
                if (index < steps.length - 1)
                  Container(
                      width: 2, height: 32, color: step.completed ? const Color(0xFFE85D04) : const Color(0xFFE5E7EB)),
              ]),
              const SizedBox(width: 12),
              Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(step.label,
                      style: TextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: step.current ? FontWeight.w700 : FontWeight.w500,
                          color: step.current ? const Color(0xFF111111) : const Color(0xFF777777)))),
            ],
          );
        }).toList(),
      ),
    );
  }
}

class _OrderInfoCard extends StatelessWidget {
  const _OrderInfoCard({required this.order});
  final OrderModel order;

  @override
  Widget build(BuildContext context) {
    return _CardSection(
      title: AppLocalizations.translate("معلومات الطلب"),
      icon: Icons.receipt_long_outlined,
      child: Wrap(
        spacing: 20,
        runSpacing: 16,
        children: [
          _Metric(icon: Icons.calendar_today_outlined, label: 'التاريخ', value: _formatDate(order.placedAt)),
          _Metric(icon: Icons.shopping_bag_outlined, label: 'المنتجات', value: '${order.itemCount} قطعة'),
          _Metric(icon: Icons.payments_outlined, label: 'الإجمالي', value: '${order.total.toStringAsFixed(2)} SAR'),
          _Metric(
              icon: Icons.credit_card_outlined,
              label: 'الدفع',
              value: order.paymentMethod == 'cash_on_delivery' ? 'عند الاستلام' : order.paymentMethod),
        ],
      ),
    );
  }
}

class _AddressCard extends StatelessWidget {
  const _AddressCard({required this.address});
  final Map<String, dynamic> address;

  @override
  Widget build(BuildContext context) {
    final values = ['governorate', 'city', 'district', 'street', 'details']
        .map((key) => address[key]?.toString() ?? '')
        .where((value) => value.isNotEmpty)
        .toList();
    return _CardSection(
      title: AppLocalizations.translate("عنوان التوصيل"),
      icon: Icons.location_on_outlined,
      child:
          Text(values.join('، '), style: const TextStyle(height: 1.6, color: Color(0xFF111111), fontFamily: 'Poppins')),
    );
  }
}

class _ProductsCard extends StatelessWidget {
  const _ProductsCard({required this.order});
  final OrderModel order;

  @override
  Widget build(BuildContext context) {
    return _CardSection(
      title: AppLocalizations.translate("المنتجات"),
      icon: Icons.inventory_2_outlined,
      child: Column(children: order.items.map((item) => _OrderItemTile(item: item)).toList()),
    );
  }
}

class _OrderItemTile extends StatelessWidget {
  const _OrderItemTile({required this.item});
  final OrderItemModel item;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: item.imageUrl == null || item.imageUrl!.isEmpty
              ? Container(
                  width: 55,
                  height: 55,
                  color: const Color(0xFFF8F9FA),
                  child: const Icon(Icons.inventory_2_outlined, color: Color(0xFFE85D04)))
              : Image.network(item.imageUrl!,
                  width: 55,
                  height: 55,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                      width: 55,
                      height: 55,
                      color: const Color(0xFFF8F9FA),
                      child: const Icon(Icons.inventory_2_outlined))),
        ),
        const SizedBox(width: 12),
        Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(item.productName,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700, fontFamily: 'Poppins', fontSize: 13)),
          const SizedBox(height: 3),
          Text('الكمية: ${item.quantity}',
              style: const TextStyle(fontSize: 12, color: Color(0xFF777777), fontFamily: 'Poppins'))
        ])),
        Text('${item.lineTotal.toStringAsFixed(2)} SAR',
            style: const TextStyle(
                fontWeight: FontWeight.w800, color: Color(0xFFE85D04), fontFamily: 'Poppins', fontSize: 14)),
      ]),
    );
  }
}

class _VendorCard extends StatelessWidget {
  const _VendorCard({required this.order, required this.onChat});
  final OrderModel order;
  final VoidCallback onChat;

  @override
  Widget build(BuildContext context) {
    final vendor = order.items.isEmpty ? 'التاجر' : order.items.first.vendorName;
    return _CardSection(
      title: AppLocalizations.translate("التاجر"),
      icon: Icons.storefront_outlined,
      child: Row(children: [
        const CircleAvatar(
            backgroundColor: Color(0xFFFFF4EC), child: Icon(Icons.storefront_outlined, color: Color(0xFFE85D04))),
        const SizedBox(width: 10),
        Expanded(child: Text(vendor, style: const TextStyle(fontWeight: FontWeight.w700, fontFamily: 'Poppins'))),
        OutlinedButton.icon(
            onPressed: onChat,
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFFE85D04),
              side: const BorderSide(color: Color(0xFFE85D04)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            icon: const Icon(Icons.chat_bubble_outline_rounded, size: 16),
            label: Text(AppLocalizations.translate("الدردشة"),
                style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w600))),
      ]),
    );
  }
}

class _CardSection extends StatelessWidget {
  const _CardSection({required this.title, required this.icon, required this.child});
  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 8, offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, color: const Color(0xFFE85D04), size: 22),
            const SizedBox(width: 10),
            Text(title,
                style: const TextStyle(
                    fontWeight: FontWeight.w700, color: Color(0xFF111111), fontSize: 15, fontFamily: 'Poppins'))
          ]),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
        width: 135,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 18, color: const Color(0xFFE85D04)),
          const SizedBox(width: 8),
          Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF777777), fontFamily: 'Poppins')),
            const SizedBox(height: 2),
            Text(value,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 12, fontFamily: 'Poppins', color: Color(0xFF111111)))
          ]))
        ]));
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
        child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.cloud_off_rounded, size: 54, color: Color(0xFF777777)),
              const SizedBox(height: 12),
              Text(message, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Poppins')),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: onRetry,
                style:
                    ElevatedButton.styleFrom(backgroundColor: const Color(0xFFE85D04), foregroundColor: Colors.white),
                child:
                    Text(AppLocalizations.translate("إعادة المحاولة"), style: const TextStyle(fontFamily: 'Poppins')),
              )
            ])));
  }
}

String _formatDate(DateTime? value) {
  if (value == null) return '—';
  final local = value.toLocal();
  String two(int number) => number.toString().padLeft(2, '0');
  return '${two(local.day)}/${two(local.month)}/${local.year}';
}
