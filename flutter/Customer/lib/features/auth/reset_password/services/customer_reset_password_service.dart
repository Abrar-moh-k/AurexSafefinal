import '../../../../core/constants/app_constants.dart';
import '../../../../core/network/api_client.dart';

class CustomerResetPasswordService {
  CustomerResetPasswordService({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<String> reset({
    required String email,
    required String token,
    required String newPassword,
    required String confirmPassword,
  }) async {
    final payload = await _apiClient.post(
      AppConstants.customerResetPasswordPath,
      body: {
        'email': email.trim().toLowerCase(),
        'token': token,
        'new_password': newPassword,
        'confirm_password': confirmPassword,
      },
    );

    return payload['message']?.toString() ??
        'Password updated successfully.';
  }
}
