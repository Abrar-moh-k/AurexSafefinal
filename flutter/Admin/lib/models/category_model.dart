class CategoryModel {
  const CategoryModel({
    required this.id,
    required this.name,
    required this.icon,
    this.description,
    this.productCount = 0,
    this.serviceCount = 0,
  });

  final int id;
  final String name;
  final String icon;
  final String? description;
  final int productCount;
  final int serviceCount;

  int get totalCount => productCount + serviceCount;

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    return CategoryModel(
      id: _asInt(json['id'] ?? json['category_id']),
      name: (json['name'] ?? json['category_name'] ?? '').toString(),
      icon: json['icon']?.toString() ?? 'category',
      description: json['description']?.toString(),
      productCount: _asInt(json['product_count'] ?? json['productCount']),
      serviceCount: _asInt(json['service_count'] ?? json['serviceCount']),
    );
  }

  static int _asInt(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}
