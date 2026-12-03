import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/token_storage.dart';
import '../models/admin_finance_models.dart';

class AdminPaymentsService {
  AdminPaymentsService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient(tokenStorage: TokenStorage(key: 'aurexsafe_admin_access_token'));
  final ApiClient _apiClient;
  Future<AdminPaymentsPage> fetch({String search = '', String? status, int page = 1}) async { final query = <String, String>{'page': '$page', 'per_page': '20', if (search.trim().isNotEmpty) 'search': search.trim(), if (status != null && status.isNotEmpty) 'status': status}; return AdminPaymentsPage.fromJson(await _apiClient.get('${AppConstants.adminPaymentsPath}?${Uri(queryParameters: query).query}')); }
  Future<AdminPaymentItem> show(int id) async { final payload = await _apiClient.get('${AppConstants.adminPaymentsPath}/$id'); return AdminPaymentItem.fromJson(payload['data'] is Map ? Map<String, dynamic>.from(payload['data']) : <String, dynamic>{}); }
  Future<AdminPaymentItem> verify(int id, {String? note}) async { final payload = await _apiClient.post('${AppConstants.adminPaymentsPath}/$id/verify', body: {if (note != null && note.trim().isNotEmpty) 'verification_note': note.trim()}); return AdminPaymentItem.fromJson(payload['data'] is Map ? Map<String, dynamic>.from(payload['data']) : <String, dynamic>{}); }
  Future<AdminPaymentItem> reject(int id, {required String note}) async { final payload = await _apiClient.post('${AppConstants.adminPaymentsPath}/$id/reject', body: {'verification_note': note.trim()}); return AdminPaymentItem.fromJson(payload['data'] is Map ? Map<String, dynamic>.from(payload['data']) : <String, dynamic>{}); }
}

class AdminFinanceExtraService {
  AdminFinanceExtraService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient(tokenStorage: TokenStorage(key: 'aurexsafe_admin_access_token'));
  final ApiClient _apiClient;
  Future<List<AdminCommissionRuleItem>> rules() async => _list(await _apiClient.get(AppConstants.adminCommissionRulesPath), AdminCommissionRuleItem.fromJson);
  Future<List<AdminCommissionEntryItem>> entries() async => _list(await _apiClient.get(AppConstants.adminCommissionEntriesPath), AdminCommissionEntryItem.fromJson);
  Future<List<AdminWalletItem>> wallets() async => _list(await _apiClient.get(AppConstants.adminWalletsPath), AdminWalletItem.fromJson);
  Future<List<AdminDisputeItem>> disputes({String? status}) async { final suffix = status == null ? '' : '?status=$status'; return _list(await _apiClient.get('${AppConstants.adminDisputesPath}$suffix'), AdminDisputeItem.fromJson); }
  Future<void> createRule({required String name, required double productRate, required double serviceRate}) async { await _apiClient.post(AppConstants.adminCommissionRulesPath, body: {'name': name, 'scope_type': 'global', 'product_rate': productRate, 'service_rate': serviceRate}); }
  Future<void> updateDisputeStatus(int id, String status) async { await _apiClient.put('${AppConstants.adminDisputesPath}/$id/status', body: {'status': status}); }
  Future<List<T>> _list<T>(Map<String, dynamic> payload, T Function(Map<String, dynamic>) parser) async { final raw = payload['data']; return raw is List ? raw.whereType<Map>().map((item) => parser(Map<String, dynamic>.from(item))).toList() : <T>[]; }
}
