import '../../../../core/auth/session_expiry_controller.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/storage/token_storage.dart';
import '../../models/auth_user.dart';

class CustomerLoginService {
  CustomerLoginService({
    ApiClient? apiClient,
    TokenStorage? tokenStorage,
  })  : _apiClient = apiClient ?? ApiClient(tokenStorage: tokenStorage),
        _tokenStorage = tokenStorage ?? TokenStorage();

  final ApiClient _apiClient;
  final TokenStorage _tokenStorage;

  Future<AuthUser> login({
    required String email,
    required String password,
    required bool rememberMe,
  }) async {
    final payload = await _apiClient.post(
      AppConstants.customerLoginPath,
      body: {
        'email': email.trim().toLowerCase(),
        'password': password,
        'remember_me': rememberMe,
      },
    );

    final token = (payload['token'] ?? payload['access_token'])?.toString().trim() ?? '';
    final rawUser = payload['user'] ?? payload['customer'];

    if (token.isEmpty || rawUser is! Map) {
      throw const ApiException(message: 'Invalid authentication response.');
    }

    await _tokenStorage.saveToken(token);
    final persisted = await _tokenStorage.readToken();
    if (persisted == null || persisted.isEmpty) {
      throw const ApiException(message: 'Failed to persist session token.');
    }

    SessionExpiryController.instance.reset();
    return AuthUser.fromJson(Map<String, dynamic>.from(rawUser));
  }
}
