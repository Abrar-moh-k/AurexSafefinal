import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/token_storage.dart';
import '../models/admin_delivery_models.dart';

class AdminDeliveryService {
  AdminDeliveryService({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient(tokenStorage: TokenStorage(key: 'aurexsafe_admin_access_token'));

  final ApiClient _apiClient;

  Future<List<AdminDeliveryModel>> deliveries({int page = 1, String? status}) async {
    final query = <String, String>{
      'page': '$page',
      'per_page': '20',
      if (status != null && status.isNotEmpty) 'status': status,
    };
    final payload = await _apiClient.get('${AppConstants.adminDeliveriesPath}?${Uri(queryParameters: query).query}');
    final raw = payload['data'];
    if (raw is! List) return <AdminDeliveryModel>[];
    return raw.whereType<Map<String, dynamic>>().map(AdminDeliveryModel.fromJson).toList();
  }

  Future<List<AdminDeliveryDriverModel>> drivers() async {
    final payload = await _apiClient.get(AppConstants.adminDeliveryDriversPath);
    final raw = payload['data'];
    if (raw is! List) return <AdminDeliveryDriverModel>[];
    return raw.whereType<Map<String, dynamic>>().map(AdminDeliveryDriverModel.fromJson).toList();
  }

  Future<void> updateDriverStatus({required int driverId, required String status, String? reason}) async {
    await _apiClient.put(
      '${AppConstants.adminDeliveryDriversPath}/$driverId/status',
      body: {
        'status': status,
        if (reason != null && reason.isNotEmpty) 'reason': reason,
      },
    );
  }

  Future<AdminDeliveryModel> assign({required int orderId, required int driverId, double? deliveryFee}) async {
    final payload = await _apiClient.post(
      '${AppConstants.adminOrdersPath}/$orderId/delivery/assign',
      body: {
        'delivery_driver_id': driverId,
        if (deliveryFee != null) 'delivery_fee': deliveryFee,
      },
    );
    return AdminDeliveryModel.fromJson((payload['data'] as Map<String, dynamic>?) ?? <String, dynamic>{});
  }
}
