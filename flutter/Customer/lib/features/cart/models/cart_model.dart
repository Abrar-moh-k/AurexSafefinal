import '../../../models/marketplace_item.dart';

class CartItemModel {
  const CartItemModel({
    required this.id,
    required this.productId,
    required this.quantity,
    required this.unitPrice,
    required this.lineTotal,
    required this.product,
    required this.stockQuantity,
    required this.inStock,
  });

  final int id;
  final int productId;
  final int quantity;
  final double unitPrice;
  final double lineTotal;
  final MarketplaceItem product;
  final int stockQuantity;
  final bool inStock;

  factory CartItemModel.fromJson(Map<String, dynamic> json) {
    final product = json['product'] is Map
        ? MarketplaceItem.fromJson(Map<String, dynamic>.from(json['product'] as Map))
        : MarketplaceItem(
            id: (json['product_id'] as num?)?.toInt() ?? 0,
            type: 'product',
            name: 'Product',
          );
    return CartItemModel(
      id: _asInt(json['id']),
      productId: _asInt(json['product_id']),
      quantity: _asInt(json['quantity']),
      unitPrice: _asDouble(json['unit_price']),
      lineTotal: _asDouble(json['line_total']),
      product: product,
      stockQuantity: _asInt(json['stock_quantity']),
      inStock: json['in_stock'] == true,
    );
  }

  static int _asInt(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static double _asDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }
}

class CartSummary {
  const CartSummary({
    required this.subtotal,
    required this.shipping,
    required this.tax,
    required this.discount,
    required this.total,
    required this.currency,
  });

  final double subtotal;
  final double shipping;
  final double tax;
  final double discount;
  final double total;
  final String currency;

  factory CartSummary.fromJson(Map<String, dynamic> json) {
    return CartSummary(
      subtotal: _asDouble(json['subtotal']),
      shipping: _asDouble(json['shipping']),
      tax: _asDouble(json['tax']),
      discount: _asDouble(json['discount']),
      total: _asDouble(json['total']),
      currency: json['currency']?.toString() ?? 'SAR',
    );
  }

  static double _asDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }
}

class CartModel {
  const CartModel({
    required this.cartId,
    required this.items,
    required this.itemCount,
    required this.couponCode,
    required this.summary,
  });

  final int cartId;
  final List<CartItemModel> items;
  final int itemCount;
  final String? couponCode;
  final CartSummary summary;

  factory CartModel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final summary = json['summary'];
    return CartModel(
      cartId: _asInt(json['cart_id']),
      items: rawItems is List
          ? rawItems
              .whereType<Map>()
              .map((item) => CartItemModel.fromJson(Map<String, dynamic>.from(item)))
              .toList()
          : const [],
      itemCount: _asInt(json['item_count']),
      couponCode: json['coupon_code']?.toString(),
      summary: summary is Map
          ? CartSummary.fromJson(Map<String, dynamic>.from(summary))
          : const CartSummary(subtotal: 0, shipping: 0, tax: 0, discount: 0, total: 0, currency: 'SAR'),
    );
  }

  static int _asInt(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}
