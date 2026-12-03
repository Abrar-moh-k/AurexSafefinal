import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../models/cart_model.dart';

class CartService {
  CartService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<CartModel> fetchCart() async {
    final payload = await _apiClient.get(AppConstants.customerCartPath);
    return _parse(payload);
  }

  Future<CartModel> add({required int productId, required int quantity}) async {
    final payload = await _apiClient.post(
      AppConstants.customerCartPath,
      body: {'product_id': productId, 'quantity': quantity},
    );
    return _parse(payload);
  }

  Future<CartModel> update({required int itemId, required int quantity}) async {
    final payload = await _apiClient.put(
      '${AppConstants.customerCartPath}/$itemId',
      body: {'quantity': quantity},
    );
    return _parse(payload);
  }

  Future<CartModel> remove(int itemId) async {
    final payload = await _apiClient.delete('${AppConstants.customerCartPath}/$itemId');
    return _parse(payload);
  }

  Future<CartModel> applyCoupon(String code) async {
    final payload = await _apiClient.post(
      AppConstants.customerApplyCouponPath,
      body: {'coupon_code': code},
    );
    return _parse(payload);
  }

  CartModel _parse(Map<String, dynamic> payload) {
    final data = payload['data'];
    if (data is! Map) {
      throw const ApiException(message: 'Invalid cart response.');
    }
    return CartModel.fromJson(Map<String, dynamic>.from(data));
  }
}
