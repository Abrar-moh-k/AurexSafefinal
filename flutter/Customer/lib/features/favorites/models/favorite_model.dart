class FavoriteModel {
  const FavoriteModel({required this.id, required this.itemType, required this.itemId, required this.name, required this.description, required this.imageUrl, required this.price, required this.rating, required this.reviewsCount});

  final int id;
  final String itemType;
  final int itemId;
  final String name;
  final String description;
  final String? imageUrl;
  final double price;
  final double rating;
  final int reviewsCount;

  bool get isProduct => itemType == 'product';

  factory FavoriteModel.fromJson(Map<String, dynamic> json) {
    final item = json['item'] is Map ? Map<String, dynamic>.from(json['item'] as Map) : <String, dynamic>{};
    final type = json['item_type']?.toString() ?? json['type']?.toString() ?? item['type']?.toString() ?? 'product';
    return FavoriteModel(
      id: _int(json['id']),
      itemType: type,
      itemId: _int(json['item_id'] ?? json['favoritable_id'] ?? item['id']),
      name: item['name']?.toString() ?? json['name']?.toString() ?? '',
      description: item['description']?.toString() ?? '',
      imageUrl: item['image_url']?.toString(),
      price: _double(item['price']),
      rating: _double(item['rating']),
      reviewsCount: _int(item['reviews_count']),
    );
  }
}

int _int(dynamic value) => value is num ? value.toInt() : int.tryParse(value?.toString() ?? '') ?? 0;
double _double(dynamic value) => value is num ? value.toDouble() : double.tryParse(value?.toString() ?? '') ?? 0;
