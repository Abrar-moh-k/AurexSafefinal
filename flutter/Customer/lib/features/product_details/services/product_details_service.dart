import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../models/marketplace_item.dart';
import '../models/product_details.dart';

class ProductDetailsService {
  ProductDetailsService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<ProductDetails> fetchProduct(int productId) async {
    final payload = await _apiClient.get('${AppConstants.customerProductPath}/$productId');
    final data = payload['data'];
    if (data is! Map) {
      throw const ApiException(message: 'Invalid product response.');
    }
    final map = Map<String, dynamic>.from(data);
    final productJson = map['product'] is Map
        ? Map<String, dynamic>.from(map['product'] as Map)
        : map;
    final related = map['related_products'] is List
        ? (map['related_products'] as List)
            .whereType<Map>()
            .map((item) => MarketplaceItem.fromJson(Map<String, dynamic>.from(item)))
            .toList()
        : const <MarketplaceItem>[];
    return ProductDetails.fromJson(productJson).withRelated(related);
  }

  Future<Map<String, dynamic>> addToCart({required int productId, required int quantity, int? variantId}) {
    return _apiClient.post(
      AppConstants.customerCartPath,
      body: {
        'product_id': productId,
        'quantity': quantity,
        if (variantId != null) 'variant_id': variantId,
      },
    );
  }
}
