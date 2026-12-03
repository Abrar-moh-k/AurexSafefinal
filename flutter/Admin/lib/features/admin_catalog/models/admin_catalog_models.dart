class AdminCatalogPagination {
  const AdminCatalogPagination({required this.currentPage, required this.lastPage, required this.perPage, required this.total});
  final int currentPage, lastPage, perPage, total;
  factory AdminCatalogPagination.fromJson(dynamic value) { final json = value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{}; return AdminCatalogPagination(currentPage: _int(json['current_page'], 1), lastPage: _int(json['last_page'], 1), perPage: _int(json['per_page'], 15), total: _int(json['total'])); }
}

class AdminCategoryItem {
  const AdminCategoryItem({required this.id, required this.name, required this.icon, required this.description, required this.status, required this.sortOrder, required this.productsCount, required this.servicesCount});
  final int id, sortOrder, productsCount, servicesCount;
  final String name, icon, description, status;
  factory AdminCategoryItem.fromJson(Map<String, dynamic> json) => AdminCategoryItem(id: _int(json['id']), name: _str(json['name']), icon: _str(json['icon']), description: _str(json['description']), status: _str(json['status']), sortOrder: _int(json['sort_order']), productsCount: _int(json['products_count']), servicesCount: _int(json['services_count']));
}

class AdminCategoryStats { const AdminCategoryStats({required this.total, required this.active, required this.inactive}); final int total, active, inactive; factory AdminCategoryStats.fromJson(Map<String, dynamic> json) => AdminCategoryStats(total: _int(json['total']), active: _int(json['active']), inactive: _int(json['inactive'])); }

class AdminCatalogItem {
  const AdminCatalogItem({required this.id, required this.name, required this.description, required this.price, required this.currency, required this.imageUrl, required this.rating, required this.reviewsCount, required this.status, required this.statusReason, required this.createdAt, required this.vendorName, required this.categoryName, required this.extra});
  final int id, reviewsCount;
  final String name, description, currency, imageUrl, status, statusReason, vendorName, categoryName;
  final double price, rating;
  final DateTime? createdAt;
  final Map<String, dynamic> extra;
  factory AdminCatalogItem.fromJson(Map<String, dynamic> json) => AdminCatalogItem(id: _int(json['id']), name: _str(json['name']), description: _str(json['description']), price: _double(json['price']), currency: _str(json['currency'], 'SAR'), imageUrl: _str(json['image_url']), rating: _double(json['rating']), reviewsCount: _int(json['reviews_count']), status: _str(json['status']), statusReason: _str(json['status_reason']), createdAt: _date(json['created_at']), vendorName: _str(_map(json['vendor'])['store_name']), categoryName: _str(_map(json['category'])['name']), extra: json);
}

class AdminCatalogStats { const AdminCatalogStats({required this.total, required this.pending, required this.approved, required this.rejected, required this.suspended}); final int total, pending, approved, rejected, suspended; factory AdminCatalogStats.fromJson(Map<String, dynamic> json) => AdminCatalogStats(total: _int(json['total']), pending: _int(json['pending']), approved: _int(json['approved']), rejected: _int(json['rejected']), suspended: _int(json['suspended'])); }

class AdminCategoriesPage { const AdminCategoriesPage({required this.items, required this.meta, required this.stats}); final List<AdminCategoryItem> items; final AdminCatalogPagination meta; final AdminCategoryStats stats; factory AdminCategoriesPage.fromJson(Map<String, dynamic> json) => AdminCategoriesPage(items: _list(json['data'], AdminCategoryItem.fromJson), meta: AdminCatalogPagination.fromJson(json['meta']), stats: AdminCategoryStats.fromJson(_map(json['stats']))); }
class AdminCatalogPage { const AdminCatalogPage({required this.items, required this.meta, required this.stats}); final List<AdminCatalogItem> items; final AdminCatalogPagination meta; final AdminCatalogStats stats; factory AdminCatalogPage.fromJson(Map<String, dynamic> json) => AdminCatalogPage(items: _list(json['data'], AdminCatalogItem.fromJson), meta: AdminCatalogPagination.fromJson(json['meta']), stats: AdminCatalogStats.fromJson(_map(json['stats']))); }

String _str(dynamic value, [String fallback = '']) => value == null || value.toString().isEmpty ? fallback : value.toString();
int _int(dynamic value, [int fallback = 0]) => value is num ? value.toInt() : int.tryParse(value?.toString() ?? '') ?? fallback;
double _double(dynamic value) => value is num ? value.toDouble() : double.tryParse(value?.toString() ?? '') ?? 0;
DateTime? _date(dynamic value) => value == null ? null : DateTime.tryParse(value.toString());
Map<String, dynamic> _map(dynamic value) => value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};
List<T> _list<T>(dynamic value, T Function(Map<String, dynamic>) parser) => value is List ? value.whereType<Map>().map((item) => parser(Map<String, dynamic>.from(item))).toList() : <T>[];
