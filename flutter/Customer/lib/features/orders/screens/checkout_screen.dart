import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/routes/app_routes.dart';
import '../../cart/models/cart_model.dart';
import '../controllers/checkout_controller.dart';

import '../../../core/localization/app_localizations.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key, this.controller, this.cartId});

  final CheckoutController? controller;
  final int? cartId;

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  late final CheckoutController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? CheckoutController();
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
            AppLocalizations.translate("إتمام الطلب"),
            style: const TextStyle(
                fontFamily: 'Poppins', fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF111111)),
          ),
        ),
        body: _buildBody(context),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_controller.isLoading && _controller.cart == null) {
      return const Center(child: CircularProgressIndicator(color: Color(0xFFE85D04)));
    }
    if (_controller.status == CheckoutStatus.error && _controller.cart == null) {
      return _ErrorState(message: _controller.errorMessage ?? 'تعذر تحميل بيانات الطلب.', onRetry: _controller.load);
    }
    if (_controller.isEmpty) {
      return Center(
          child:
              Text(AppLocalizations.translate('سلة المشتريات فارغة.'), style: const TextStyle(fontFamily: 'Poppins')));
    }

    final cart = _controller.cart!;
    return Directionality(
      textDirection: Directionality.of(context),
      child: Form(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 30),
          children: [
            _CustomerCard(controller: _controller),
            const SizedBox(height: 12),
            _AddressCard(controller: _controller),
            const SizedBox(height: 12),
            _ItemsCard(cart: cart),
            const SizedBox(height: 12),
            _SummaryCard(summary: cart.summary),
            const SizedBox(height: 12),
            _PaymentCard(controller: _controller),
            const SizedBox(height: 12),
            _SectionCard(
              title: AppLocalizations.translate('ملاحظات الطلب (اختياري)'),
              icon: Icons.notes_outlined,
              child: TextField(
                controller: _controller.notesController,
                minLines: 2,
                maxLines: 4,
                style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
                decoration: InputDecoration(
                  hintText: AppLocalizations.translate("أي ملاحظة ترغب بإضافتها للتاجر؟"),
                  hintStyle: const TextStyle(color: Color(0xFF777777), fontFamily: 'Poppins', fontSize: 13),
                  alignLabelWithHint: true,
                  filled: true,
                  fillColor: const Color(0xFFF8F9FA),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: Color(0xFFE5E7EB))),
                  enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: Color(0xFFE5E7EB))),
                  focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(13),
                      borderSide: const BorderSide(color: Color(0xFFE85D04), width: 1.5)),
                ),
              ),
            ),
            if (_controller.errorMessage != null) ...[
              const SizedBox(height: 12),
              _InlineError(message: _controller.errorMessage!),
            ],
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: _controller.isSubmitting ? null : () => _submit(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFE85D04),
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(50),
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              icon: _controller.isSubmitting
                  ? const SizedBox(
                      width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.lock_outline_rounded, size: 18),
              label: Text(
                AppLocalizations.translate(_controller.isSubmitting ? 'جارٍ تأكيد الطلب...' : 'تأكيد الطلب'),
                style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700, fontSize: 15),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submit(BuildContext context) async {
    final order = await _controller.submitOrder();
    if (!mounted || order == null) return;
    Navigator.of(context).pushReplacementNamed(AppRoutes.payment,
        arguments: {'orderId': order.id, 'provider': _controller.paymentMethod});
  }
}

class _CustomerCard extends StatelessWidget {
  const _CustomerCard({required this.controller});
  final CheckoutController controller;

  @override
  Widget build(BuildContext context) {
    final customer = controller.customer;
    return _SectionCard(
      title: AppLocalizations.translate("بيانات العميل"),
      icon: Icons.person_outline_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _InfoLine(icon: Icons.badge_outlined, value: customer?.name ?? '—'),
          _InfoLine(icon: Icons.phone_outlined, value: customer?.phone ?? '—'),
          _InfoLine(icon: Icons.email_outlined, value: customer?.email ?? '—'),
        ],
      ),
    );
  }
}

class _AddressCard extends StatelessWidget {
  const _AddressCard({required this.controller});
  final CheckoutController controller;

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: AppLocalizations.translate("عنوان التوصيل"),
      icon: Icons.location_on_outlined,
      child: Column(
        children: [
          if (controller.savedAddresses.isNotEmpty) ...[
            Row(children: [
              Expanded(
                  child: DropdownButtonFormField<int>(
                      value: controller.selectedAddressId,
                      dropdownColor: Colors.white,
                      decoration: InputDecoration(
                        labelText: AppLocalizations.translate("العنوان المحفوظ"),
                        labelStyle: const TextStyle(fontFamily: 'Poppins', color: Color(0xFF777777)),
                        prefixIcon: const Icon(Icons.bookmark_border_rounded, color: Color(0xFFE85D04)),
                        filled: true,
                        fillColor: const Color(0xFFF8F9FA),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(13),
                            borderSide: const BorderSide(color: Color(0xFFE5E7EB))),
                        enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(13),
                            borderSide: const BorderSide(color: Color(0xFFE5E7EB))),
                        focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(13),
                            borderSide: const BorderSide(color: Color(0xFFE85D04), width: 1.5)),
                      ),
                      items: controller.savedAddresses
                          .map((address) => DropdownMenuItem<int>(
                              value: address.id,
                              child: Text('${address.label} -${address.city}',
                                  overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Poppins'))))
                          .toList(),
                      onChanged: (id) {
                        if (id == null) return;
                        final address = controller.savedAddresses.firstWhere((item) => item.id == id);
                        controller.selectAddress(address);
                      })),
              const SizedBox(width: 8),
              IconButton(
                  tooltip: AppLocalizations.translate("إدارة العناوين"),
                  onPressed: () => Navigator.of(context).pushNamed(AppRoutes.addresses),
                  icon: const Icon(Icons.settings_outlined, color: Color(0xFFE85D04)))
            ]),
            const SizedBox(height: 12),
          ],
          _AddressField(controller: controller.governorateController, label: 'المحافظة', icon: Icons.map_outlined),
          _AddressField(controller: controller.cityController, label: 'المدينة', icon: Icons.location_city_outlined),
          _AddressField(
              controller: controller.districtController, label: 'الحي / المنطقة', icon: Icons.apartment_outlined),
          _AddressField(controller: controller.streetController, label: 'الشارع', icon: Icons.signpost_outlined),
          _AddressField(
              controller: controller.detailsController,
              label: 'تفاصيل إضافية',
              icon: Icons.home_work_outlined,
              requiredField: false),
        ],
      ),
    );
  }
}

class _AddressField extends StatelessWidget {
  const _AddressField({required this.controller, required this.label, required this.icon, this.requiredField = true});
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final bool requiredField;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: controller,
        style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
        decoration: InputDecoration(
          labelText: requiredField ? '$label *' : label,
          labelStyle: const TextStyle(fontFamily: 'Poppins', color: Color(0xFF777777)),
          prefixIcon: Icon(icon, color: const Color(0xFFE85D04)),
          filled: true,
          fillColor: const Color(0xFFF8F9FA),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: Color(0xFFE5E7EB))),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: Color(0xFFE5E7EB))),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),
              borderSide: const BorderSide(color: Color(0xFFE85D04), width: 1.5)),
        ),
      ),
    );
  }
}

class _ItemsCard extends StatelessWidget {
  const _ItemsCard({required this.cart});
  final CartModel cart;

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: '${AppLocalizations.translate('مراجعة المنتجات')} (${cart.itemCount})',
      icon: Icons.shopping_bag_outlined,
      child: Column(
        children: cart.items.map((item) => _CartItemTile(item: item)).toList(),
      ),
    );
  }
}

class _CartItemTile extends StatelessWidget {
  const _CartItemTile({required this.item});
  final CartItemModel item;

  @override
  Widget build(BuildContext context) {
    final image = item.product.imageUrl;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: image == null || image.isEmpty
                ? Container(
                    width: 60,
                    height: 60,
                    color: const Color(0xFFF8F9FA),
                    child: const Icon(Icons.inventory_2_outlined, color: Color(0xFFE85D04)))
                : Image.network(image,
                    width: 60,
                    height: 60,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                        width: 60,
                        height: 60,
                        color: const Color(0xFFF8F9FA),
                        child: const Icon(Icons.inventory_2_outlined))),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.product.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, color: Color(0xFF111111), fontFamily: 'Poppins', fontSize: 13)),
                const SizedBox(height: 4),
                Text('${AppLocalizations.translate('الكمية')}: ${item.quantity}',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF777777), fontFamily: 'Poppins')),
              ],
            ),
          ),
          Text('${item.lineTotal.toStringAsFixed(2)}${item.product.currency}',
              style: const TextStyle(
                  fontWeight: FontWeight.w800, color: Color(0xFFE85D04), fontFamily: 'Poppins', fontSize: 14)),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.summary});
  final dynamic summary;

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: AppLocalizations.translate("ملخص الطلب"),
      icon: Icons.receipt_long_outlined,
      child: Column(
        children: [
          _PriceLine(
              label: AppLocalizations.translate('المجموع الفرعي'), value: summary.subtotal, currency: summary.currency),
          _PriceLine(label: AppLocalizations.translate('التوصيل'), value: summary.shipping, currency: summary.currency),
          _PriceLine(label: AppLocalizations.translate('الضريبة'), value: summary.tax, currency: summary.currency),
          if (summary.discount > 0)
            _PriceLine(
                label: AppLocalizations.translate('الخصم'),
                value: -summary.discount,
                currency: summary.currency,
                color: Colors.green),
          const Divider(height: 24, color: Color(0xFFE5E7EB)),
          _PriceLine(
              label: AppLocalizations.translate('الإجمالي'),
              value: summary.total,
              currency: summary.currency,
              emphasized: true),
        ],
      ),
    );
  }
}

class _PriceLine extends StatelessWidget {
  const _PriceLine(
      {required this.label, required this.value, required this.currency, this.color, this.emphasized = false});
  final String label;
  final double value;
  final String currency;
  final Color? color;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text(label,
              style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: emphasized ? 15 : 13,
                  fontWeight: emphasized ? FontWeight.w700 : FontWeight.w500,
                  color: color ?? const Color(0xFF777777))),
          const Spacer(),
          Text('${value.toStringAsFixed(2)}$currency',
              style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: emphasized ? 16 : 13,
                  fontWeight: FontWeight.w800,
                  color: color ?? (emphasized ? const Color(0xFFE85D04) : const Color(0xFF111111)))),
        ],
      ),
    );
  }
}

class _PaymentCard extends StatelessWidget {
  const _PaymentCard({required this.controller});
  final CheckoutController controller;

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: AppLocalizations.translate("طريقة الدفع"),
      icon: Icons.payments_outlined,
      child: Column(
        children: [
          RadioListTile<String>(
            value: 'cash_on_delivery',
            groupValue: controller.paymentMethod,
            onChanged: (value) {
              if (value != null) controller.setPaymentMethod(value);
            },
            contentPadding: EdgeInsets.zero,
            title: const Text('الدفع عند الاستلام',
                style: TextStyle(fontWeight: FontWeight.w700, fontFamily: 'Poppins', fontSize: 14)),
            subtitle: const Text('سيتم الدفع نقدًا عند وصول الطلب',
                style: TextStyle(fontFamily: 'Poppins', fontSize: 12, color: Color(0xFF777777))),
            activeColor: const Color(0xFFE85D04),
          ),
          RadioListTile<String>(
            value: 'bank_transfer',
            groupValue: controller.paymentMethod,
            onChanged: (value) {
              if (value != null) controller.setPaymentMethod(value);
            },
            contentPadding: EdgeInsets.zero,
            title: const Text('التحويل البنكي',
                style: TextStyle(fontWeight: FontWeight.w700, fontFamily: 'Poppins', fontSize: 14)),
            subtitle: const Text('ستراجع الإدارة التحويل قبل اعتماد الطلب',
                style: TextStyle(fontFamily: 'Poppins', fontSize: 12, color: Color(0xFF777777))),
            activeColor: const Color(0xFFE85D04),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.icon, required this.child});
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
                    fontWeight: FontWeight.w700, fontSize: 15, color: Color(0xFF111111), fontFamily: 'Poppins'))
          ]),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.value});
  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Icon(icon, size: 18, color: const Color(0xFF777777)),
        const SizedBox(width: 8),
        Expanded(
            child: Text(value,
                style: const TextStyle(color: Color(0xFF111111), fontFamily: 'Poppins', fontWeight: FontWeight.w500)))
      ]),
    );
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: Colors.red.withOpacity(0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.red.withOpacity(0.2))),
      child: Text(message, style: const TextStyle(color: Colors.red, fontFamily: 'Poppins', fontSize: 12)),
    );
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
