import '../../../../core/constants/app_constants.dart';
import '../../../../core/network/api_client.dart';

class CustomerForgotPasswordService {
  CustomerForgotPasswordService({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<String> requestReset({required String email}) async {
    final payload = await _apiClient.post(
      AppConstants.customerForgotPasswordPath,
      body: {
        'email': email.trim().toLowerCase(),
      },
    );

    return payload['message']?.toString() ??
        'Password reset instructions have been sent to your email.';
  }
}
