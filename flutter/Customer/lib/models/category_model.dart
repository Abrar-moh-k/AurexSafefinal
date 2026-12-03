class CategoryModel {
  const CategoryModel({
    required this.id,
    required this.name,
    this.nameEn,
    required this.icon,
    this.description,
    this.image,
    this.categoryType = 'category',
    this.level = 1,
    this.parentId,
    this.productCount = 0,
    this.serviceCount = 0,
    this.children = const <CategoryModel>[],
  });

  final int id;
  final String name;
  final String? nameEn;
  final String icon;
  final String? description;
  final String? image;
  final String categoryType;
  final int level;
  final int? parentId;
  final int productCount;
  final int serviceCount;
  final List<CategoryModel> children;

  int get totalCount => productCount + serviceCount;

  bool get isSection => categoryType == 'section';

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    final childrenRaw = json['children'];
    final children = <CategoryModel>[];
    if (childrenRaw is List) {
      children.addAll(
        childrenRaw
            .whereType<Map>()
            .map((item) => CategoryModel.fromJson(Map<String, dynamic>.from(item))),
      );
    }

    return CategoryModel(
      id: _asInt(json['id'] ?? json['category_id']),
      name: (json['name'] ?? json['category_name'] ?? '').toString(),
      nameEn: json['name_en']?.toString(),
      icon: json['icon']?.toString() ?? 'category',
      description: json['description']?.toString(),
      image: json['image']?.toString(),
      categoryType: json['category_type']?.toString() ?? 'category',
      level: _asInt(json['level'] ?? 1),
      parentId: json['parent_id'] is num ? (json['parent_id'] as num).toInt() : (json['parent_id'] is String ? int.tryParse(json['parent_id']) : null),
      productCount: _asInt(json['product_count'] ?? json['products_count'] ?? json['productCount']),
      serviceCount: _asInt(json['service_count'] ?? json['services_count'] ?? json['serviceCount']),
      children: children,
    );
  }

  static int _asInt(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}
