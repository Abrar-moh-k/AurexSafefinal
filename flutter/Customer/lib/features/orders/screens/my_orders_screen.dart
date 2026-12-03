import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/routes/app_routes.dart';
import '../controllers/my_orders_controller.dart';
import '../models/order_list_item_model.dart';

import '../../../core/localization/app_localizations.dart';

class MyOrdersScreen extends StatefulWidget {
  const MyOrdersScreen({super.key, this.controller});
  final MyOrdersController? controller;

  @override
  State<MyOrdersScreen> createState() => _MyOrdersScreenState();
}

class _MyOrdersScreenState extends State<MyOrdersScreen> {
  late final MyOrdersController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? MyOrdersController();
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
    return Directionality(
      textDirection: Directionality.of(context),
      child: AnimatedBuilder(
        animation: _controller,
        builder: (_, __) => Scaffold(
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
              AppLocalizations.translate("طلباتي"),
              style: const TextStyle(
                  fontFamily: 'Poppins', fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF111111)),
            ),
          ),
          body: Column(
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                child: Row(
                  children: [
                    _Filter(label: 'الكل', value: null, controller: _controller),
                    _Filter(label: 'قيد المراجعة', value: 'pending', controller: _controller),
                    _Filter(label: 'جاري التجهيز', value: 'processing', controller: _controller),
                    _Filter(label: 'تم الشحن', value: 'shipped', controller: _controller),
                    _Filter(label: 'تم التسليم', value: 'delivered', controller: _controller),
                  ],
                ),
              ),
              Expanded(child: _body(context)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    if (_controller.isLoading && _controller.orders.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: Color(0xFFE85D04)));
    }
    if (_controller.status == MyOrdersStatus.error && _controller.orders.isEmpty) {
      return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(_controller.errorMessage ?? 'تعذر تحميل الطلبات.', style: const TextStyle(fontFamily: 'Poppins')),
        const SizedBox(height: 12),
        ElevatedButton(
          onPressed: _controller.load,
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFE85D04), foregroundColor: Colors.white),
          child: Text(AppLocalizations.translate("إعادة المحاولة"), style: const TextStyle(fontFamily: 'Poppins')),
        )
      ]));
    }
    if (_controller.orders.isEmpty) {
      return RefreshIndicator(
          color: const Color(0xFFE85D04),
          onRefresh: _controller.load,
          child: ListView(children: [
            const SizedBox(height: 170),
            const Center(child: Icon(Icons.receipt_long_outlined, size: 62, color: Color(0xFF777777))),
            const SizedBox(height: 12),
            Center(
                child: Text(AppLocalizations.translate("لا توجد طلبات حتى الآن"),
                    style: const TextStyle(fontFamily: 'Poppins', color: Color(0xFF777777))))
          ]));
    }
    return RefreshIndicator(
      color: const Color(0xFFE85D04),
      onRefresh: _controller.load,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: _controller.orders.length,
        itemBuilder: (_, index) {
          final item = _controller.orders[index];
          return _OrderCard(
              item: item, onTap: () => Navigator.of(context).pushNamed(AppRoutes.orderTracking, arguments: item.id));
        },
      ),
    );
  }
}

class _Filter extends StatelessWidget {
  const _Filter({required this.label, required this.value, required this.controller});
  final String label;
  final String? value;
  final MyOrdersController controller;

  @override
  Widget build(BuildContext context) {
    final selected = controller.selectedStatus == value;
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: ChoiceChip(
        label: Text(AppLocalizations.translate(label), style: const TextStyle(fontFamily: 'Poppins')),
        selected: selected,
        onSelected: (_) => controller.load(filter: value),
        selectedColor: const Color(0xFFE85D04),
        backgroundColor: Colors.white,
        labelStyle: TextStyle(
          color: selected ? Colors.white : const Color(0xFF111111),
          fontWeight: selected ? FontWeight.w700 : FontWeight.normal,
          fontFamily: 'Poppins',
        ),
        side: BorderSide(color: selected ? const Color(0xFFE85D04) : const Color(0xFFE5E7EB)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.item, required this.onTap});
  final OrderListItemModel item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 8, offset: const Offset(0, 2)),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                        child: Text(item.orderNumber,
                            style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: Color(0xFFE85D04),
                                fontFamily: 'Poppins',
                                fontSize: 15))),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE85D04).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(item.statusLabel,
                          style: const TextStyle(
                              color: Color(0xFFE85D04),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              fontFamily: 'Poppins')),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(children: [
                  const Icon(Icons.shopping_bag_outlined, size: 18, color: Color(0xFF777777)),
                  const SizedBox(width: 6),
                  Text('${item.itemCount} منتج',
                      style: const TextStyle(fontFamily: 'Poppins', color: Color(0xFF777777))),
                  const Spacer(),
                  Text('${item.total.toStringAsFixed(2)} ر.س',
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, color: Color(0xFF111111), fontFamily: 'Poppins', fontSize: 15)),
                  const SizedBox(width: 6),
                  const Icon(Icons.chevron_left_rounded, color: Color(0xFF777777))
                ]),
                if (item.placedAt != null)
                  Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(_date(item.placedAt!),
                          style: const TextStyle(fontSize: 12, color: Color(0xFF9CA3AF), fontFamily: 'Poppins'))),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _date(DateTime value) =>
    '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';
