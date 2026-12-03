import '../../../core/network/api_client.dart';
import '../../../core/storage/token_storage.dart';
import '../models/admin_management_models.dart';

class AdminUsersService {
  AdminUsersService({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient(tokenStorage: TokenStorage(key: 'aurexsafe_admin_access_token'));
  final ApiClient _apiClient;

  Future<AdminUsersPage> fetch({String search = '', String? role, String? status, int page = 1}) async {
    final query = <String, String>{
      'page': '$page',
      'per_page': '15',
      if (search.trim().isNotEmpty) 'search': search.trim(),
      if (role != null && role.isNotEmpty) 'role': role,
      if (status != null && status.isNotEmpty) 'status': status,
    };
    final payload = await _apiClient.get('/admin/users?${Uri(queryParameters: query).query}');
    return AdminUsersPage.fromJson(payload);
  }

  Future<AdminUserModel> show(int id) async {
    final payload = await _apiClient.get('/admin/users/$id');
    return AdminUserModel.fromJson(_map(payload['data']));
  }

  Future<AdminUserModel> updateStatus(int id, {required String status, String? reason}) async {
    final payload = await _apiClient.put('/admin/users/$id/status', body: {'status': status, 'reason': reason});
    return AdminUserModel.fromJson(_map(payload['data']));
  }
}

class AdminVendorsService {
  AdminVendorsService({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient(tokenStorage: TokenStorage(key: 'aurexsafe_admin_access_token'));
  final ApiClient _apiClient;

  Future<AdminVendorsPage> fetch({String search = '', String? status, int page = 1}) async {
    final query = <String, String>{
      'page': '$page',
      'per_page': '15',
      if (search.trim().isNotEmpty) 'search': search.trim(),
      if (status != null && status.isNotEmpty) 'status': status,
    };
    final payload = await _apiClient.get('/admin/vendors?${Uri(queryParameters: query).query}');
    return AdminVendorsPage.fromJson(payload);
  }

  Future<AdminVendorModel> show(int id) async {
    final payload = await _apiClient.get('/admin/vendors/$id');
    return AdminVendorModel.fromJson(_map(payload['data']));
  }

  Future<AdminVendorModel> action(int id, String action, {String? reason}) async {
    final payload = await _apiClient.post(
      '/admin/vendors/$id/$action',
      body: reason == null ? null : {'reason': reason},
    );
    return AdminVendorModel.fromJson(_map(payload['data']));
  }

  Future<AdminVendorModel> markUnderReview(int vendorId) async {
    final payload = await _apiClient.post('/admin/vendors/$vendorId/under-review');
    return AdminVendorModel.fromJson(_map(payload['data']));
  }

  Future<AdminVendorModel> requestAdditionalInfo(int vendorId, String notes) async {
    final payload = await _apiClient.post('/admin/vendors/$vendorId/request-info', body: {'notes': notes});
    return AdminVendorModel.fromJson(_map(payload['data']));
  }

  Future<AdminVendorModel> reviewDocument(int vendorId, int docId, {required String status, String? reason}) async {
    final payload = await _apiClient.post(
      '/admin/vendors/$vendorId/documents/$docId/review',
      body: {'status': status, if (reason != null && reason.isNotEmpty) 'reason': reason},
    );
    return AdminVendorModel.fromJson(_map(payload['data']));
  }

  Future<AdminVendorModel> reviewBankAccount(int vendorId, int bankId, {required String status, String? reason}) async {
    final payload = await _apiClient.post(
      '/admin/vendors/$vendorId/bank-accounts/$bankId/review',
      body: {'status': status, if (reason != null && reason.isNotEmpty) 'reason': reason},
    );
    return AdminVendorModel.fromJson(_map(payload['data']));
  }
}

class AdminUsersPage {
  const AdminUsersPage({required this.items, required this.meta, required this.stats});
  final List<AdminUserModel> items;
  final AdminPagination meta;
  final AdminUserStats stats;
  factory AdminUsersPage.fromJson(Map<String, dynamic> json) => AdminUsersPage(
        items: _list(json['data'], AdminUserModel.fromJson),
        meta: AdminPagination.fromJson(json['meta']),
        stats: AdminUserStats.fromJson(_map(json['stats'])),
      );
}

class AdminVendorsPage {
  const AdminVendorsPage({required this.items, required this.meta, required this.stats});
  final List<AdminVendorModel> items;
  final AdminPagination meta;
  final AdminVendorStats stats;
  factory AdminVendorsPage.fromJson(Map<String, dynamic> json) => AdminVendorsPage(
        items: _list(json['data'], AdminVendorModel.fromJson),
        meta: AdminPagination.fromJson(json['meta']),
        stats: AdminVendorStats.fromJson(_map(json['stats'])),
      );
}

Map<String, dynamic> _map(dynamic value) => value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};
List<T> _list<T>(dynamic value, T Function(Map<String, dynamic>) parser) =>
    value is List ? value.whereType<Map>().map((item) => parser(Map<String, dynamic>.from(item))).toList() : <T>[];
