import '../../../models/marketplace_item.dart';
import 'product_variant.dart';

class ProductDetails {
  const ProductDetails({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    required this.currency,
    this.compareAtPrice,
    this.model3dUrl,
    this.variants = const [],
    required this.images,
    required this.specifications,
    required this.stockQuantity,
    required this.rating,
    required this.reviewsCount,
    required this.sku,
    this.vendorId = 0,
    required this.vendorName,
    required this.categoryName,
    required this.relatedProducts,
    this.isFavorite = false,
  });

  final int id;
  final String name;
  final String description;
  final double price;
  final String currency;
  final double? compareAtPrice;
  final String? model3dUrl;
  final List<ProductVariant> variants;
  final List<String> images;
  final Map<String, dynamic> specifications;
  final int stockQuantity;
  final double rating;
  final int reviewsCount;
  final String? sku;
  final int vendorId;
  final String vendorName;
  final String categoryName;
  final List<MarketplaceItem> relatedProducts;
  final bool isFavorite;

  bool get inStock => stockQuantity > 0;
  bool get hasPromotion => compareAtPrice != null && compareAtPrice! > price;
  bool get has3dModel => model3dUrl != null && model3dUrl!.isNotEmpty;

  factory ProductDetails.fromJson(Map<String, dynamic> json) {
    final vendor = json['vendor'];
    final category = json['category'];
    final imageList = json['images'];
    final specs = json['specifications'];
    final rawImages = imageList is List
        ? imageList.map((image) => image.toString()).where((image) => image.isNotEmpty).toList()
        : [if (json['image_url'] != null) json['image_url'].toString()];
    final normalizedImages = rawImages
        .map(MarketplaceItem.normalizeImageUrl)
        .whereType<String>()
        .where((item) => item.isNotEmpty)
        .toList();

    return ProductDetails(
      id: _asInt(json['id']),
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      price: _asDouble(json['price']),
      currency: json['currency']?.toString() ?? 'SAR',
      compareAtPrice: _asNullableDouble(json['compare_at_price']),
      model3dUrl: json['model_3d_url']?.toString(),
      variants: json['variants'] is List
          ? (json['variants'] as List)
              .whereType<Map>()
              .map((item) => ProductVariant.fromJson(Map<String, dynamic>.from(item)))
              .toList()
          : const [],
      images: normalizedImages,
      specifications: specs is Map ? Map<String, dynamic>.from(specs) : const {},
      stockQuantity: _asInt(json['stock_quantity']),
      rating: _asDouble(json['rating']),
      reviewsCount: _asInt(json['reviews_count']),
      sku: json['sku']?.toString(),
      vendorId: vendor is Map ? _asInt(vendor['id']) : 0,
      vendorName: vendor is Map ? vendor['name']?.toString() ?? 'AurexSafe Vendor' : 'AurexSafe Vendor',
      categoryName: category is Map ? category['name']?.toString() ?? '' : '',
      relatedProducts: const [],
      isFavorite: json['is_favorite'] == true,
    );
  }

  ProductDetails withRelated(List<MarketplaceItem> related) {
    return ProductDetails(
      id: id,
      name: name,
      description: description,
      price: price,
      currency: currency,
      compareAtPrice: compareAtPrice,
      model3dUrl: model3dUrl,
      variants: variants,
      images: images,
      specifications: specifications,
      stockQuantity: stockQuantity,
      rating: rating,
      reviewsCount: reviewsCount,
      sku: sku,
      vendorId: vendorId,
      vendorName: vendorName,
      categoryName: categoryName,
      relatedProducts: related,
      isFavorite: isFavorite,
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

  static double? _asNullableDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }
}
