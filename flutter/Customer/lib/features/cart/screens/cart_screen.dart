import 'package:flutter/material.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_async_state.dart';
import '../../home/widgets/customer_bottom_navigation.dart';
import '../controllers/cart_controller.dart';
import '../models/cart_model.dart';

/// Shopping cart.
///
/// Presentation only: every mutation goes through [CartController] which calls
/// the backend and replaces the local cart with the server response, so prices
/// and totals are always the server's numbers.
class CartScreen extends StatefulWidget {
  const CartScreen({super.key, this.controller});

  final CartController? controller;

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  late final CartController _controller;
  late final bool _ownsController;
  late final TextEditingController _couponController;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? CartController();
    _ownsController = widget.controller == null;
    _couponController = TextEditingController();
    WidgetsBinding.instance.addPostFrameCallback((_) => _controller.load());
  }

  @override
  void dispose() {
    if (_ownsController) _controller.dispose();
    _couponController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final cart = _controller.cart;
        return Scaffold(
          appBar: AppBar(
            title: Text(
              cart == null
                  ? AppLocalizations.translate('سلة المشتريات')
                  : '${AppLocalizations.translate('سلة المشتريات')} (${cart.itemCount})',
            ),
            actions: [
              if (cart != null && cart.items.isNotEmpty)
                IconButton(
                  tooltip: AppLocalizations.translate('تحديث السلة'),
                  onPressed: _controller.actionLoading ? null : _controller.load,
                  icon: const Icon(Icons.refresh_rounded),
                ),
            ],
          ),
          body: _buildBody(context, cart),
          bottomNavigationBar: const CustomerBottomNavigation(currentIndex: 3),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, CartModel? cart) {
    if (_controller.isLoading && cart == null) {
      return AppLoadingState(message: AppLocalizations.translate('جارٍ تحميل السلة...'));
    }

    if (_controller.status == CartStatus.error && cart == null) {
      return AppErrorState(
        message: _controller.errorMessage ?? AppLocalizations.translate('تعذر تحميل السلة.'),
        onRetry: _controller.load,
      );
    }

    if (cart == null || cart.items.isEmpty) {
      return AppEmptyState(
        icon: Icons.shopping_cart_outlined,
        message: AppLocalizations.translate('سلتك فارغة حاليًا.'),
        action: FilledButton(
          onPressed: () => Navigator.of(context).pushReplacementNamed(AppRoutes.home),
          child: Text(AppLocalizations.translate('تصفح المنتجات')),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final horizontal = constraints.maxWidth >= 600 ? 24.0 : 14.0;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                Expanded(
                  child: RefreshIndicator(
                    color: context.appPrimary,
                    onRefresh: _controller.load,
                    child: ListView.builder(
                      padding: EdgeInsets.fromLTRB(horizontal, 12, horizontal, 16),
                      itemCount: cart.items.length,
                      itemBuilder: (_, index) => _CartItemCard(
                        item: cart.items[index],
                        busy: _controller.actionLoading,
                        controller: _controller,
                      ),
                    ),
                  ),
                ),
                _CheckoutSheet(
                  cart: cart,
                  controller: _controller,
                  couponController: _couponController,
                  horizontal: horizontal,
                  onCoupon: _applyCoupon,
                  onCheckout: () => Navigator.of(context)
                      .pushNamed(AppRoutes.checkout, arguments: {'cartId': cart.cartId}),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _applyCoupon() async {
    final code = _couponController.text.trim();
    if (code.isEmpty) {
      _snack(AppLocalizations.translate('أدخل كود الخصم أولاً.'), isError: true);
      return;
    }
    await _controller.applyCoupon(code);
    if (!mounted) return;
    if (_controller.errorMessage != null) {
      _snack(_controller.errorMessage!, isError: true);
      return;
    }
    _snack(AppLocalizations.translate('تم تطبيق كود الخصم.'));
  }

  void _snack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
        ),
      );
  }
}

class _CartItemCard extends StatelessWidget {
  const _CartItemCard({required this.item, required this.controller, required this.busy});

  final CartItemModel item;
  final CartController controller;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final canIncrease = !busy && item.quantity < item.stockQuantity;
    final canDecrease = !busy && item.quantity > 1;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.appBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 78,
            height: 78,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: context.appSurfaceMuted,
              borderRadius: BorderRadius.circular(14),
            ),
            child: _ProductImage(url: item.product.imageUrl),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        item.product.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          height: 1.35,
                          color: context.appTextPrimary,
                        ),
                      ),
                    ),
                    if (!busy)
                      InkResponse(
                        onTap: () => controller.removeItem(item.id),
                        radius: 20,
                        child: Padding(
                          padding: const EdgeInsets.all(2),
                          child: Icon(Icons.delete_outline_rounded, color: context.appDanger, size: 20),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 1),
                Text(
                  item.product.vendorName ?? AppLocalizations.translate('متجر أوركس سيف'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: context.appTextSecondary),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        '${item.unitPrice.toStringAsFixed(2)} ${item.product.currency}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: context.appPrimary,
                        ),
                      ),
                    ),
                    const Spacer(),
                    _QuantityStepper(
                      quantity: item.quantity,
                      stock: item.stockQuantity,
                      onIncrease: canIncrease ? () => controller.updateQuantity(item.id, item.quantity + 1) : null,
                      onDecrease: canDecrease ? () => controller.updateQuantity(item.id, item.quantity - 1) : null,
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

class _ProductImage extends StatelessWidget {
  const _ProductImage({required this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    final value = url;
    if (value == null || value.isEmpty) {
      return Icon(Icons.inventory_2_outlined, color: context.appPrimary, size: 30);
    }
    return Image.network(
      value,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => Icon(Icons.inventory_2_outlined, color: context.appPrimary, size: 30),
    );
  }
}

class _QuantityStepper extends StatelessWidget {
  const _QuantityStepper({
    required this.quantity,
    required this.stock,
    required this.onIncrease,
    required this.onDecrease,
  });

  final int quantity;
  final int stock;
  final VoidCallback? onIncrease;
  final VoidCallback? onDecrease;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.appSurfaceMuted,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.appBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _StepButton(icon: Icons.remove, onTap: onDecrease, semanticLabel: 'تقليل الكمية'),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 28),
            child: Text(
              '$quantity',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: context.appTextPrimary),
            ),
          ),
          _StepButton(icon: Icons.add, onTap: onIncrease, semanticLabel: 'زيادة الكمية'),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.onTap, required this.semanticLabel});

  final IconData icon;
  final VoidCallback? onTap;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return IconButton(
      onPressed: onTap,
      tooltip: AppLocalizations.translate(semanticLabel),
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
      padding: EdgeInsets.zero,
      icon: Icon(
        icon,
        size: 16,
        color: enabled ? context.appTextPrimary : context.appTextSecondary.withOpacity(0.4),
      ),
    );
  }
}

class _CheckoutSheet extends StatelessWidget {
  const _CheckoutSheet({
    required this.cart,
    required this.controller,
    required this.couponController,
    required this.horizontal,
    required this.onCoupon,
    required this.onCheckout,
  });

  final CartModel cart;
  final CartController controller;
  final TextEditingController couponController;
  final double horizontal;
  final VoidCallback onCoupon;
  final VoidCallback onCheckout;

  @override
  Widget build(BuildContext context) {
    final summary = cart.summary;
    return Material(
      color: context.appSurface,
      elevation: 0,
      child: SafeArea(
        top: false,
        child: Container(
          padding: EdgeInsets.fromLTRB(horizontal, 16, horizontal, 12),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: context.appBorder)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: couponController,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => onCoupon(),
                      decoration: InputDecoration(
                        hintText: AppLocalizations.translate('أدخل كود الخصم'),
                        prefixIcon: const Icon(Icons.local_offer_outlined, size: 18),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: controller.actionLoading ? null : onCoupon,
                    child: Text(AppLocalizations.translate('تطبيق')),
                  ),
                ],
              ),
              if (cart.couponCode != null && cart.couponCode!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(Icons.check_circle_rounded, size: 16, color: context.appSuccess),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${AppLocalizations.translate('كود مُطبّق')}: ${cart.couponCode}',
                        style: TextStyle(fontSize: 12, color: context.appTextSecondary),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              _SummaryRow(label: AppLocalizations.translate('المجموع الفرعي'), value: summary.subtotal, currency: summary.currency),
              if (summary.shipping > 0)
                _SummaryRow(label: AppLocalizations.translate('الشحن'), value: summary.shipping, currency: summary.currency),
              if (summary.tax > 0)
                _SummaryRow(label: AppLocalizations.translate('الضريبة'), value: summary.tax, currency: summary.currency),
              if (summary.discount > 0)
                _SummaryRow(
                  label: AppLocalizations.translate('الخصم'),
                  value: -summary.discount,
                  currency: summary.currency,
                  highlight: true,
                ),
              Divider(height: 18, color: context.appBorder),
              _SummaryRow(
                label: AppLocalizations.translate('الإجمالي'),
                value: summary.total,
                currency: summary.currency,
                strong: true,
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: controller.actionLoading ? null : onCheckout,
                  child: controller.actionLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : Text(AppLocalizations.translate('إتمام الشراء')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    required this.currency,
    this.strong = false,
    this.highlight = false,
  });

  final String label;
  final double value;
  final String currency;
  final bool strong;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final color = strong
        ? context.appTextPrimary
        : highlight
            ? context.appSuccess
            : context.appTextSecondary;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: strong ? FontWeight.w800 : FontWeight.w500,
                fontSize: strong ? 15 : 13,
                color: color,
              ),
            ),
          ),
          Text(
            '${value.toStringAsFixed(2)} $currency',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: strong ? 17 : 13.5,
              color: strong ? context.appPrimary : color,
            ),
          ),
        ],
      ),
    );
  }
}
