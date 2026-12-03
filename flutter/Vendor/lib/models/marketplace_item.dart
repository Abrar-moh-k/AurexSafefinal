class MarketplaceItem {
  const MarketplaceItem({
    required this.id,
    required this.type,
    required this.name,
    this.description,
    this.price,
    this.currency = 'SAR',
    this.priceUnit,
    this.imageUrl,
    this.rating,
    this.reviewsCount = 0,
    this.vendorName,
    this.categoryName,
  });

  final int id;
  final String type;
  final String name;
  final String? description;
  final double? price;
  final String currency;
  final String? priceUnit;
  final String? imageUrl;
  final double? rating;
  final int reviewsCount;
  final String? vendorName;
  final String? categoryName;

  bool get isProduct => type == 'product';
  bool get isService => type == 'service';

  factory MarketplaceItem.fromJson(Map<String, dynamic> json) {
    final vendor = json['vendor'];
    final category = json['category'];
    return MarketplaceItem(
      id: _asInt(json['id']),
      type: json['type']?.toString() ?? 'product',
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString(),
      price: _asDouble(json['price']),
      currency: json['currency']?.toString() ?? 'SAR',
      priceUnit: json['price_unit']?.toString(),
      imageUrl: json['image_url']?.toString(),
      rating: _asDouble(json['rating']),
      reviewsCount: _asInt(json['reviews_count']),
      vendorName: vendor is Map ? vendor['name']?.toString() : null,
      categoryName: category is Map ? category['name']?.toString() : null,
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
