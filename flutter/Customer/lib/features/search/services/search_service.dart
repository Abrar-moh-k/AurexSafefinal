import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../models/marketplace_item.dart';

/// Filter set applied to the marketplace search endpoint. Each field maps
/// directly to a documented query parameter on `/customer/search`.
class SearchFilters {
  const SearchFilters({
    this.sectionId,
    this.subCategoryId,
    this.brand,
    this.city,
    this.minPrice,
    this.maxPrice,
    this.availability,
    this.verifiedVendor = false,
    this.bestseller = false,
    this.offers = false,
    this.minVendorRating,
  });

  final int? sectionId;
  final int? subCategoryId;
  final String? brand;
  final String? city;
  final double? minPrice;
  final double? maxPrice;
  final String? availability;
  final bool verifiedVendor;
  final bool bestseller;
  final bool offers;
  final double? minVendorRating;

  bool get isEmpty =>
      sectionId == null &&
      subCategoryId == null &&
      brand == null &&
      city == null &&
      minPrice == null &&
      maxPrice == null &&
      availability == null &&
      !verifiedVendor &&
      !bestseller &&
      !offers &&
      minVendorRating == null;

  SearchFilters copyWith({
    int? sectionId,
    int? subCategoryId,
    String? brand,
    String? city,
    double? minPrice,
    double? maxPrice,
    String? availability,
    bool? verifiedVendor,
    bool? bestseller,
    bool? offers,
    double? minVendorRating,
  }) {
    return SearchFilters(
      sectionId: sectionId ?? this.sectionId,
      subCategoryId: subCategoryId ?? this.subCategoryId,
      brand: brand ?? this.brand,
      city: city ?? this.city,
      minPrice: minPrice ?? this.minPrice,
      maxPrice: maxPrice ?? this.maxPrice,
      availability: availability ?? this.availability,
      verifiedVendor: verifiedVendor ?? this.verifiedVendor,
      bestseller: bestseller ?? this.bestseller,
      offers: offers ?? this.offers,
      minVendorRating: minVendorRating ?? this.minVendorRating,
    );
  }
}

class SearchResult {
  const SearchResult({required this.items, required this.total, required this.lastPage});

  final List<MarketplaceItem> items;
  final int total;
  final int lastPage;
}

class SearchService {
  SearchService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<SearchResult> search({
    required String query,
    String type = 'all',
    int? categoryId,
    String? sort,
    int page = 1,
    SearchFilters filters = const SearchFilters(),
  }) async {
    final parameters = <String, String>{
      'q': query.trim(),
      'type': type,
      'page': '$page',
      'limit': '20',
      if (categoryId != null) 'category_id': '$categoryId',
      if (sort != null && sort.isNotEmpty) 'sort': sort,
      if (filters.sectionId != null) 'section_id': '${filters.sectionId}',
      if (filters.subCategoryId != null) 'sub_category_id': '${filters.subCategoryId}',
      if (filters.brand != null && filters.brand!.isNotEmpty) 'brand': filters.brand!,
      if (filters.city != null && filters.city!.isNotEmpty) 'city': filters.city!,
      if (filters.minPrice != null) 'min_price': filters.minPrice!.toString(),
      if (filters.maxPrice != null) 'max_price': filters.maxPrice!.toString(),
      if (filters.availability != null && filters.availability!.isNotEmpty)
        'availability': filters.availability!,
      if (filters.verifiedVendor) 'verified_vendor': '1',
      if (filters.bestseller) 'bestseller': '1',
      if (filters.offers) 'offers': '1',
      if (filters.minVendorRating != null) 'min_vendor_rating': filters.minVendorRating!.toString(),
    };
    final path = '${AppConstants.customerSearchPath}?${Uri(queryParameters: parameters).query}';
    final payload = await _apiClient.get(path);
    final rawItems = payload['data'];
    final meta = payload['meta'];
    if (rawItems is! List) {
      throw const ApiException(message: 'Invalid search response.');
    }

    return SearchResult(
      items: rawItems
          .whereType<Map>()
          .map((item) => MarketplaceItem.fromJson(Map<String, dynamic>.from(item)))
          .toList(),
      total: meta is Map ? _asInt(meta['total']) : rawItems.length,
      lastPage: meta is Map ? _asInt(meta['last_page'], fallback: 1) : 1,
    );
  }

  static int _asInt(dynamic value, {int fallback = 0}) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }
}
