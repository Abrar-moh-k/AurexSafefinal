import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/token_storage.dart';
import '../models/admin_system_models.dart';

class AdminNotificationsService {
  AdminNotificationsService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient(tokenStorage: TokenStorage(key: 'aurexsafe_admin_access_token'));
  final ApiClient _apiClient;
  Future<AdminNotificationsPage> fetch({String search = '', bool unreadOnly = false, int page = 1}) async { final query = <String, String>{'page': '$page', 'per_page': '20', if (search.trim().isNotEmpty) 'search': search.trim(), if (unreadOnly) 'unread_only': '1'}; return AdminNotificationsPage.fromJson(await _apiClient.get('${AppConstants.adminNotificationsPath}?${Uri(queryParameters: query).query}')); }
  Future<void> read(int id) => _apiClient.post('${AppConstants.adminNotificationsPath}/$id/read');
  Future<void> readAll() => _apiClient.post('${AppConstants.adminNotificationsPath}/read-all');
}

class AdminReportsService {
  AdminReportsService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient(tokenStorage: TokenStorage(key: 'aurexsafe_admin_access_token'));
  final ApiClient _apiClient;
  Future<AdminReportData> fetch({String period = 'month'}) async { final payload = await _apiClient.get('${AppConstants.adminReportsPath}?period=$period'); return AdminReportData.fromJson(_mapSystemService(payload['data'])); }
}

class AdminSettingsService {
  AdminSettingsService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient(tokenStorage: TokenStorage(key: 'aurexsafe_admin_access_token'));
  final ApiClient _apiClient;
  Future<AdminSettingsData> fetch() async { final payload = await _apiClient.get(AppConstants.adminSettingsPath); return AdminSettingsData.fromJson(_mapSystemService(payload['data'])); }
  Future<AdminSettingsData> update(Map<String, dynamic> settings) async { final payload = await _apiClient.put(AppConstants.adminSettingsPath, body: {'settings': settings}); return AdminSettingsData.fromJson(_mapSystemService(payload['data'])); }
}

class AdminRolesService {
  AdminRolesService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient(tokenStorage: TokenStorage(key: 'aurexsafe_admin_access_token'));
  final ApiClient _apiClient;
  Future<AdminRolesData> fetch() async { final payload = await _apiClient.get(AppConstants.adminRolesPath); return AdminRolesData.fromJson(_mapSystemService(payload['data'])); }
  Future<AdminRoleItem> updatePermissions(int roleId, List<int> permissionIds) async { final payload = await _apiClient.put('${AppConstants.adminRolesPath}/$roleId/permissions', body: {'permission_ids': permissionIds}); return AdminRoleItem.fromJson(_mapSystemService(payload['data'])); }
}

class AdminProfileService {
  AdminProfileService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient(tokenStorage: TokenStorage(key: 'aurexsafe_admin_access_token'));
  final ApiClient _apiClient;
  Future<Map<String, dynamic>> fetch() async { final payload = await _apiClient.get(AppConstants.adminProfilePath); return _mapSystemService(payload['user']); }
  Future<Map<String, dynamic>> update(Map<String, dynamic> body) async { final payload = await _apiClient.put(AppConstants.adminProfilePath, body: body); return _mapSystemService(payload['user']); }
  Future<void> changePassword({required String currentPassword, required String newPassword, required String confirmation}) => _apiClient.put(AppConstants.adminChangePasswordPath, body: {'current_password': currentPassword, 'new_password': newPassword, 'new_password_confirmation': confirmation});
}

Map<String, dynamic> _mapSystemService(dynamic value) => value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};
