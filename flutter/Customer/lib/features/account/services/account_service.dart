import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../models/account_model.dart';

/// Result of requesting an ownership code for a new email/phone value.
class ContactVerificationResult {
  const ContactVerificationResult({
    required this.channel,
    this.valueMasked,
    this.expiresAt,
    this.message,
  });

  final String channel;
  final String? valueMasked;
  final DateTime? expiresAt;
  final String? message;
}

class AccountService {
  AccountService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();
  final ApiClient _apiClient;

  Future<CustomerProfileModel> fetchProfile() async {
    final payload = await _apiClient.get(AppConstants.customerProfilePath);
    final data = payload['data'];
    if (data is! Map) throw const ApiException(message: 'Invalid profile response.');
    return CustomerProfileModel.fromJson(Map<String, dynamic>.from(data));
  }

  Future<UserSettingsModel> fetchSettings() async {
    final payload = await _apiClient.get('${AppConstants.customerProfilePath.replaceFirst('/profile', '/settings')}');
    final data = payload['data'];
    if (data is! Map) throw const ApiException(message: 'Invalid settings response.');
    return UserSettingsModel.fromJson(Map<String, dynamic>.from(data));
  }

  Future<CustomerProfileModel> updateProfile({required String name, required String email, required String phone}) async {
    final payload = await _apiClient.put(AppConstants.customerProfilePath, body: {'name': name.trim(), 'email': email.trim(), 'phone': phone.trim()});
    final data = payload['data'];
    if (data is! Map) throw const ApiException(message: 'Invalid updated profile response.');
    return CustomerProfileModel.fromJson(Map<String, dynamic>.from(data));
  }

  Future<CustomerProfileModel> uploadProfileImage(String filePath) async {
    final payload = await _apiClient.postMultipart('${AppConstants.customerProfilePath}/image', filePath: filePath);
    final data = payload['data'];
    if (data is! Map || data['user'] is! Map) throw const ApiException(message: 'Invalid profile image response.');
    final current = await fetchProfile();
    final userJson = Map<String, dynamic>.from(data['user'] as Map);
    return CustomerProfileModel(user: current.user.copyWith(name: userJson['name']?.toString(), email: userJson['email']?.toString(), phone: userJson['phone']?.toString(), profileImage: userJson['profile_image']?.toString()), stats: current.stats, settings: current.settings);
  }

  Future<UserSettingsModel> updateSettings(UserSettingsModel settings) async {
    final payload = await _apiClient.put('/customer/settings', body: {
      'language': settings.language,
      'theme': settings.theme,
      'font_size': settings.fontSize,
      'notification_orders': settings.notificationOrders,
      'notification_services': settings.notificationServices,
      'notification_offers': settings.notificationOffers,
      'notification_chat': settings.notificationChat,
      'notification_marketing': settings.notificationMarketing,
      'notifications_enabled': settings.notificationsEnabled,
    });
    final data = payload['data'];
    if (data is! Map) throw const ApiException(message: 'Invalid settings update response.');
    return UserSettingsModel.fromJson(Map<String, dynamic>.from(data));
  }

  Future<void> changePassword({required String currentPassword, required String newPassword, required String confirmation}) async {
    await _apiClient.post('/customer/settings/change-password', body: {'current_password': currentPassword, 'new_password': newPassword, 'new_password_confirmation': confirmation});
  }

  Future<void> logoutAll() async => _apiClient.post('/customer/settings/logout-all');

  Future<List<AccountSessionModel>> fetchSessions() async {
    final payload = await _apiClient.get('/customer/sessions');
    final data = payload['data'];
    if (data is! List) return const <AccountSessionModel>[];
    return data.whereType<Map>().map((e) => AccountSessionModel.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  Future<void> logoutOthers() async => _apiClient.post('/customer/sessions/logout-others');

  Future<void> revokeSession(int id) async => _apiClient.delete('/customer/sessions/$id');

  /// Sends an ownership code to the new email/phone. The value is **not**
  /// applied until [confirmContactVerification] succeeds.
  Future<ContactVerificationResult> requestContactVerification({
    required String channel,
    required String value,
    required String password,
  }) async {
    final payload = await _apiClient.post('/customer/contact-verification', body: {
      'channel': channel,
      'value': value.trim(),
      'password': password,
    });
    final data = payload['data'] is Map ? Map<String, dynamic>.from(payload['data'] as Map) : const <String, dynamic>{};
    return ContactVerificationResult(
      channel: channel,
      valueMasked: data['value_masked']?.toString(),
      expiresAt: data['expires_at'] == null ? null : DateTime.tryParse(data['expires_at'].toString()),
      message: payload['message']?.toString(),
    );
  }

  Future<String> confirmContactVerification({required String channel, required String code}) async {
    final payload = await _apiClient.post('/customer/contact-verification/confirm', body: {
      'channel': channel,
      'code': code.trim(),
    });
    return payload['message']?.toString() ?? 'تم التحقق وتحديث البيانات.';
  }
  Future<void> deleteAccount(String password) async => _apiClient.delete('/customer/account', body: {'password': password});
}
