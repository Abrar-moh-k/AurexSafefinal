import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/token_storage.dart';
import '../models/admin_order_models.dart';

class AdminOrdersService {
  AdminOrdersService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient(tokenStorage: TokenStorage(key: 'aurexsafe_admin_access_token'));
  final ApiClient _apiClient;

  Future<AdminOrdersPage> fetch({String search = '', String? status, String? paymentStatus, int page = 1}) async {
    final query = <String, String>{'page': '$page', 'per_page': '15', if (search.trim().isNotEmpty) 'search': search.trim(), if (status != null && status.isNotEmpty) 'status': status, if (paymentStatus != null && paymentStatus.isNotEmpty) 'payment_status': paymentStatus};
    final payload = await _apiClient.get('${AppConstants.adminOrdersPath}?${Uri(queryParameters: query).query}');
    return AdminOrdersPage.fromJson(payload);
  }

  Future<AdminOrder> show(int id) async {
    final payload = await _apiClient.get('${AppConstants.adminOrdersPath}/$id');
    return AdminOrder.fromJson(_mapOrderService(payload['data']));
  }

  Future<AdminOrder> updateStatus(int id, String status, {String? reason}) async {
    final payload = await _apiClient.put('${AppConstants.adminOrdersPath}/$id/status', body: {'status': status, if (reason != null) 'reason': reason});
    return AdminOrder.fromJson(_mapOrderService(payload['data']));
  }
}

class AdminServiceRequestsService {
  AdminServiceRequestsService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient(tokenStorage: TokenStorage(key: 'aurexsafe_admin_access_token'));
  final ApiClient _apiClient;

  Future<AdminServiceRequestsPage> fetch({String search = '', String? status, int page = 1}) async {
    final query = <String, String>{'page': '$page', 'per_page': '15', if (search.trim().isNotEmpty) 'search': search.trim(), if (status != null && status.isNotEmpty) 'status': status};
    final payload = await _apiClient.get('${AppConstants.adminServiceRequestsPath}?${Uri(queryParameters: query).query}');
    return AdminServiceRequestsPage.fromJson(payload);
  }

  Future<AdminServiceRequest> show(int id) async {
    final payload = await _apiClient.get('${AppConstants.adminServiceRequestsPath}/$id');
    return AdminServiceRequest.fromJson(_mapOrderService(payload['data']));
  }

  Future<AdminServiceRequest> updateStatus(int id, String status, {String? reason}) async {
    final payload = await _apiClient.put('${AppConstants.adminServiceRequestsPath}/$id/status', body: {'status': status, if (reason != null) 'reason': reason});
    return AdminServiceRequest.fromJson(_mapOrderService(payload['data']));
  }
}

Map<String, dynamic> _mapOrderService(dynamic value) => value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};
