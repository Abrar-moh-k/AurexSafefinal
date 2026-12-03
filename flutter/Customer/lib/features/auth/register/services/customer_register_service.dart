import '../../../../core/constants/app_constants.dart';
import '../../../../core/network/api_client.dart';
import '../../models/auth_user.dart';
import '../models/register_result.dart';

class CustomerRegisterService {
  CustomerRegisterService({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<RegisterResult> register({
    required String name,
    required String email,
    required String phone,
    required String password,
    required String passwordConfirmation,
    required bool termsAccepted,
  }) async {
    final payload = await _apiClient.post(
      AppConstants.customerRegisterPath,
      body: {
        'name': name.trim(),
        'email': email.trim().toLowerCase(),
        'phone': phone.trim(),
        'password': password,
        'password_confirmation': passwordConfirmation,
        'terms_accepted': termsAccepted,
      },
    );

    final userJson = payload['user'];
    if (userJson is! Map<String, dynamic>) {
      throw const ApiException(message: 'Invalid registration response.');
    }

    return RegisterResult(
      user: AuthUser.fromJson(userJson),
      requiresLogin: payload['requires_login'] == true,
    );
  }
}
