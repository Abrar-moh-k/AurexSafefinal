import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../models/notification_model.dart';

class NotificationService {
  NotificationService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();
  final ApiClient _apiClient;

  Future<List<NotificationModel>> fetchAll() async {
    final payload = await _apiClient.get(AppConstants.customerNotificationsPath);
    final data = payload['data'];
    if (data is! List) throw const ApiException(message: 'Invalid notifications response.');
    return data.whereType<Map>().map((item) => NotificationModel.fromJson(Map<String, dynamic>.from(item))).toList();
  }

  Future<void> markRead(int id) async => _apiClient.put('${AppConstants.customerNotificationsPath}/$id/read');
  Future<void> markAllRead() async => _apiClient.put('${AppConstants.customerNotificationsPath}/read-all');
  Future<void> delete(int id) async => _apiClient.delete('${AppConstants.customerNotificationsPath}/$id');
  Future<void> deleteAll() async => _apiClient.delete(AppConstants.customerNotificationsPath);

  Future<void> registerDevice({required String platform, required String pushToken}) async {
    await _apiClient.post(AppConstants.customerDevicesPath, body: {'platform': platform, 'push_token': pushToken});
  }

  Future<void> revokeDevice(int deviceId) async {
    await _apiClient.put('${AppConstants.customerDevicesPath}/$deviceId/revoke');
  }

  /// Revokes by token because logout only knows the FCM token, not the row id.
  Future<void> revokeDeviceForToken(String pushToken) async {
    await _apiClient.post('${AppConstants.customerDevicesPath}/revoke-token', body: {'push_token': pushToken});
  }
}
