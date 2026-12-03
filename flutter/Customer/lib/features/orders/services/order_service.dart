import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../../auth/models/auth_user.dart';
import '../../cart/models/cart_model.dart';
import '../models/order_model.dart';
import '../models/order_list_item_model.dart';

class CheckoutData {
  const CheckoutData({required this.cart, required this.customer});

  final CartModel cart;
  final AuthUser customer;
}

class OrderStatusSnapshot {
  const OrderStatusSnapshot({required this.id, required this.orderNumber, required this.status, required this.statusLabel, this.updatedAt});

  final int id;
  final String orderNumber;
  final String status;
  final String statusLabel;
  final DateTime? updatedAt;
}

class OrderService {
  OrderService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<CheckoutData> fetchCheckoutData() async {
    final results = await Future.wait<dynamic>([
      _apiClient.get(AppConstants.customerCartPath),
      _apiClient.get(AppConstants.customerProfilePath),
    ]);
    return CheckoutData(
      cart: _parseCart(results[0] as Map<String, dynamic>),
      customer: _parseCustomer(results[1] as Map<String, dynamic>),
    );
  }

  Future<OrderModel> createOrder({
    required Map<String, String> deliveryAddress,
    required String paymentMethod,
    String? notes,
  }) async {
    final payload = await _apiClient.post(
      AppConstants.customerOrdersPath,
      body: {
        'delivery_address': deliveryAddress,
        'payment_method': paymentMethod,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
    );
    return _parseOrder(payload);
  }

  Future<List<OrderListItemModel>> fetchOrders({String? status}) async {
    final suffix = status == null ? '' : '?status=$status';
    final payload = await _apiClient.get('${AppConstants.customerOrdersPath}$suffix');
    final data = payload['data'];
    if (data is! List) throw const ApiException(message: 'Invalid orders response.');
    return data.whereType<Map>().map((item) => OrderListItemModel.fromJson(Map<String, dynamic>.from(item))).toList();
  }

  Future<OrderModel> fetchOrder(int orderId) async {
    final payload = await _apiClient.get('${AppConstants.customerOrdersPath}/$orderId');
    return _parseOrder(payload);
  }

  Future<OrderStatusSnapshot> fetchOrderStatus(int orderId) async {
    final payload = await _apiClient.get('${AppConstants.customerOrdersPath}/$orderId/status');
    final data = payload['data'];
    if (data is! Map) throw const ApiException(message: 'Invalid order status response.');
    final json = Map<String, dynamic>.from(data);
    return OrderStatusSnapshot(
      id: _asInt(json['id']),
      orderNumber: json['order_number']?.toString() ?? '',
      status: json['status']?.toString() ?? 'pending',
      statusLabel: json['status_label']?.toString() ?? 'قيد المراجعة',
      updatedAt: json['updated_at'] == null ? null : DateTime.tryParse(json['updated_at'].toString()),
    );
  }

  CartModel _parseCart(Map<String, dynamic> payload) {
    final data = payload['data'];
    if (data is! Map) throw const ApiException(message: 'Invalid cart response.');
    return CartModel.fromJson(Map<String, dynamic>.from(data));
  }

  AuthUser _parseCustomer(Map<String, dynamic> payload) {
    final data = payload['data'] ?? payload['user'] ?? payload['customer'];
    if (data is! Map) throw const ApiException(message: 'Invalid profile response.');
    return AuthUser.fromJson(Map<String, dynamic>.from(data));
  }

  int _asInt(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  OrderModel _parseOrder(Map<String, dynamic> payload) {
    final data = payload['data'];
    if (data is! Map) throw const ApiException(message: 'Invalid order response.');
    return OrderModel.fromJson(Map<String, dynamic>.from(data));
  }
}
