class MarketplaceItem {
  const MarketplaceItem({
    required this.id,
    required this.type,
    required this.name,
    this.description,
    this.price,
    this.currency = 'SAR',
    this.compareAtPrice,
    this.isBestSeller = false,
    this.priceUnit,
    this.imageUrl,
    this.rating,
    this.reviewsCount = 0,
    this.vendorId,
    this.vendorName,
    this.categoryName,
  });

  final int id;
  final String type;
  final String name;
  final String? description;
  final double? price;
  final String currency;
  final double? compareAtPrice;
  final bool isBestSeller;
  final String? priceUnit;
  final String? imageUrl;
  final double? rating;
  final int reviewsCount;
  final int? vendorId;
  final String? vendorName;
  final String? categoryName;

  bool get isProduct => type == 'product';
  bool get isService => type == 'service';
  bool get isVendor => type == 'vendor';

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
      compareAtPrice: _asDouble(json['compare_at_price']),
      isBestSeller: json['is_best_seller'] == true,
      priceUnit: json['price_unit']?.toString(),
      imageUrl: normalizeImageUrl(json['image_url']?.toString()),
      rating: _asDouble(json['rating']),
      reviewsCount: _asInt(json['reviews_count']),
      vendorId: vendor is Map ? _asNullableInt(vendor['id']) : null,
      vendorName: vendor is Map ? vendor['name']?.toString() : null,
      categoryName: category is Map ? category['name']?.toString() : null,
    );
  }

  static String? normalizeImageUrl(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final trimmed = raw.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri != null && uri.host.contains('placehold.co')) {
      final path = uri.path;
      if (!path.endsWith('/png') && !path.endsWith('.png') && !path.endsWith('.jpg') && !path.endsWith('.webp')) {
        return uri.replace(path: '$path/png').toString();
      }
    }
    return trimmed;
  }

  static int _asInt(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static int? _asNullableInt(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }

  static double? _asDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }
}
