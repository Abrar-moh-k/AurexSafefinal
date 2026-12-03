import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/token_storage.dart';
import '../models/admin_support_models.dart';

class AdminComplaintsService {
  AdminComplaintsService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient(tokenStorage: TokenStorage(key: 'aurexsafe_admin_access_token'));
  final ApiClient _apiClient;

  Future<AdminComplaintsPage> fetch({String search = '', String? status, String? complaintType, int page = 1}) async {
    final query = <String, String>{'page': '$page', 'per_page': '15', if (search.trim().isNotEmpty) 'search': search.trim(), if (status != null && status.isNotEmpty) 'status': status, if (complaintType != null && complaintType.isNotEmpty) 'complaint_type': complaintType};
    final payload = await _apiClient.get('${AppConstants.adminComplaintsPath}?${Uri(queryParameters: query).query}');
    return AdminComplaintsPage.fromJson(payload);
  }

  Future<AdminComplaint> show(int id) async {
    final payload = await _apiClient.get('${AppConstants.adminComplaintsPath}/$id');
    return AdminComplaint.fromJson(_mapSupportService(payload['data']));
  }

  Future<AdminComplaint> updateStatus(int id, String status, {String? resolution}) async {
    final payload = await _apiClient.put('${AppConstants.adminComplaintsPath}/$id/status', body: {'status': status, if (resolution != null) 'resolution': resolution});
    return AdminComplaint.fromJson(_mapSupportService(payload['data']));
  }
}

class AdminChatService {
  AdminChatService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient(tokenStorage: TokenStorage(key: 'aurexsafe_admin_access_token'));
  final ApiClient _apiClient;

  Future<AdminChatPage> fetch({String search = '', bool unreadOnly = false, int page = 1}) async {
    final query = <String, String>{'page': '$page', 'per_page': '15', if (search.trim().isNotEmpty) 'search': search.trim(), if (unreadOnly) 'unread_only': '1'};
    final payload = await _apiClient.get('${AppConstants.adminChatPath}?${Uri(queryParameters: query).query}');
    return AdminChatPage.fromJson(payload);
  }

  Future<AdminChatThread> show(int id) async {
    final payload = await _apiClient.get('${AppConstants.adminChatPath}/$id');
    return AdminChatThread.fromJson(_mapSupportService(payload['data']));
  }
}

Map<String, dynamic> _mapSupportService(dynamic value) => value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};
