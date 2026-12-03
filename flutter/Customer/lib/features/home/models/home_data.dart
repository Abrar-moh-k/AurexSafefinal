import '../../../models/category_model.dart';
import '../../../models/marketplace_item.dart';
import '../../auth/models/auth_user.dart';

class HomeData {
  const HomeData({
    required this.profile,
    required this.categories,
    required this.featuredProducts,
    required this.featuredServices,
    required this.unreadNotificationsCount,
    required this.unreadChatsCount,
    List<MarketplaceItem> popularProducts = const [],
    List<MarketplaceItem> popularServices = const [],
  })  : _popularProducts = popularProducts,
        _popularServices = popularServices;

  final AuthUser profile;
  final List<CategoryModel> categories;
  final List<MarketplaceItem> featuredProducts;
  final List<MarketplaceItem> featuredServices;
  final int unreadNotificationsCount;
  final int unreadChatsCount;
  final List<MarketplaceItem> _popularProducts;
  final List<MarketplaceItem> _popularServices;

  List<MarketplaceItem> get popularProducts =>
      _popularProducts.isEmpty ? _ranked(featuredProducts) : _popularProducts;

  List<MarketplaceItem> get popularServices =>
      _popularServices.isEmpty ? _ranked(featuredServices) : _popularServices;

  static List<MarketplaceItem> _ranked(List<MarketplaceItem> items) {
    final ranked = [...items];
    ranked.sort((a, b) {
      final ratingCompare = (b.rating ?? 0).compareTo(a.rating ?? 0);
      if (ratingCompare != 0) return ratingCompare;
      return b.reviewsCount.compareTo(a.reviewsCount);
    });
    return ranked;
  }

  factory HomeData.fromJson(Map<String, dynamic> json) {
    final categoriesJson = _list(json['categories']);
    final productsJson = _list(json['featured_products']);
    final servicesJson = _list(json['featured_services']);
    final popularProductsJson = _list(json['popular_products']);
    final popularServicesJson = _list(json['popular_services']);

    return HomeData(
      profile: AuthUser.fromJson(_map(json['profile'])),
      categories: categoriesJson.map(CategoryModel.fromJson).toList(),
      featuredProducts: productsJson.map(MarketplaceItem.fromJson).toList(),
      featuredServices: servicesJson.map(MarketplaceItem.fromJson).toList(),
      unreadNotificationsCount: _asInt(json['unread_notifications_count']),
      unreadChatsCount: _asInt(json['unread_chats_count']),
      popularProducts:
          popularProductsJson.map(MarketplaceItem.fromJson).toList(),
      popularServices:
          popularServicesJson.map(MarketplaceItem.fromJson).toList(),
    );
  }

  static List<Map<String, dynamic>> _list(dynamic value) {
    if (value is! List) return const [];
    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  static Map<String, dynamic> _map(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    return const {};
  }

  static int _asInt(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}
