import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/token_storage.dart';
import '../models/admin_dashboard_model.dart';

class AdminDashboardService {
  AdminDashboardService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient(tokenStorage: TokenStorage(key: 'aurexsafe_admin_access_token'));
  final ApiClient _apiClient;

  Future<AdminDashboardModel> fetch({String period = 'month', DateTime? dateFrom, DateTime? dateTo}) async {
    final query = <String, String>{'period': period, if (dateFrom != null) 'date_from': _dateOnly(dateFrom), if (dateTo != null) 'date_to': _dateOnly(dateTo)};
    final payload = await _apiClient.get('${AppConstants.adminDashboardPath}?${Uri(queryParameters: query).query}');
    final data = payload['data'];
    if (data is! Map<String, dynamic>) throw const ApiException(message: 'استجابة لوحة التحكم غير صالحة.');
    return AdminDashboardModel.fromJson(data);
  }

  String _dateOnly(DateTime value) => '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
}
