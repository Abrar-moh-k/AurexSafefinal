class ProductVariant {
  const ProductVariant({
    required this.id,
    required this.name,
    required this.value,
    required this.stockQuantity,
    this.sku,
    this.price,
    this.imageUrl,
    this.isActive = true,
  });

  final int id;
  final String name;
  final String value;
  final int stockQuantity;
  final String? sku;
  final double? price;
  final String? imageUrl;
  final bool isActive;

  bool get inStock => isActive && stockQuantity > 0;

  factory ProductVariant.fromJson(Map<String, dynamic> json) {
    return ProductVariant(
      id: _asInt(json['id']),
      name: json['name']?.toString() ?? '',
      value: json['value']?.toString() ?? '',
      stockQuantity: _asInt(json['stock_quantity']),
      sku: json['sku']?.toString(),
      price: _asDouble(json['price']),
      imageUrl: json['image_url']?.toString(),
      isActive: json['is_active'] != false,
    );
  }

  static int _asInt(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static double? _asDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }
}
