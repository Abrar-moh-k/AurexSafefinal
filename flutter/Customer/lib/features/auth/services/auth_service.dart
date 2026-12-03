import '../../../core/auth/session_expiry_controller.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/token_storage.dart';
import '../models/auth_user.dart';

class AuthCheckResult {
  const AuthCheckResult({
    required this.authenticated,
    this.user,
  });

  final bool authenticated;
  final AuthUser? user;
}

class AuthService {
  AuthService({
    ApiClient? apiClient,
    TokenStorage? tokenStorage,
  })  : _apiClient = apiClient ?? ApiClient(tokenStorage: tokenStorage),
        _tokenStorage = tokenStorage ?? TokenStorage();

  final ApiClient _apiClient;
  final TokenStorage _tokenStorage;

  Future<AuthCheckResult> checkCustomerAuthentication() async {
    final token = await _tokenStorage.readToken();
    if (token == null || token.isEmpty) {
      return const AuthCheckResult(authenticated: false);
    }

    try {
      final payload = await _apiClient.get(AppConstants.customerAuthCheckPath);
      final userJson = payload['user'];
      if (payload['authenticated'] != true || userJson is! Map<String, dynamic>) {
        await _tokenStorage.clearToken();
        return const AuthCheckResult(authenticated: false);
      }

      return AuthCheckResult(
        authenticated: true,
        user: AuthUser.fromJson(userJson),
      );
    } on ApiException catch (error) {
      if (error.isUnauthorized) {
        await _tokenStorage.clearToken();
        return const AuthCheckResult(authenticated: false);
      }
      rethrow;
    }
  }

  Future<AuthUser> login({
    required String email,
    required String password,
  }) async {
    return _loginAt(
      AppConstants.loginPath,
      email: email,
      password: password,
    );
  }

  Future<AuthUser> loginCustomer({
    required String email,
    required String password,
    bool rememberMe = false,
  }) async {
    final payload = await _apiClient.post(
      AppConstants.customerLoginPath,
      body: {
        'email': email.trim().toLowerCase(),
        'password': password,
        'remember_me': rememberMe,
      },
    );

    final dataMap = payload['data'] is Map ? Map<String, dynamic>.from(payload['data'] as Map) : null;
    final token = payload['token']?.toString() ??
        payload['access_token']?.toString() ??
        dataMap?['token']?.toString() ??
        dataMap?['access_token']?.toString();
    final userJson = payload['user'] ?? payload['customer'] ?? dataMap?['user'];
    if (token == null || token.trim().isEmpty || userJson is! Map<String, dynamic>) {
      throw const ApiException(message: 'Invalid login response.');
    }

    await _tokenStorage.saveToken(token);
    final persisted = await _tokenStorage.readToken();
    if (persisted == null || persisted.isEmpty) {
      throw const ApiException(message: 'تعذر حفظ جلسة المستخدم على الجهاز.');
    }
    SessionExpiryController.instance.reset();
    return AuthUser.fromJson(userJson);
  }

  Future<AuthUser> _loginAt(
    String path, {
    required String email,
    required String password,
  }) async {
    final payload = await _apiClient.post(
      path,
      body: {
        'email': email.trim().toLowerCase(),
        'password': password,
      },
    );

    final dataMap = payload['data'] is Map ? Map<String, dynamic>.from(payload['data'] as Map) : null;
    final token = payload['token']?.toString() ??
        payload['access_token']?.toString() ??
        dataMap?['token']?.toString() ??
        dataMap?['access_token']?.toString();
    final userJson = payload['user'] ?? dataMap?['user'];
    if (token == null || token.trim().isEmpty || userJson is! Map<String, dynamic>) {
      throw const ApiException(message: 'Invalid login response.');
    }

    await _tokenStorage.saveToken(token);
    final persisted = await _tokenStorage.readToken();
    if (persisted == null || persisted.isEmpty) {
      throw const ApiException(message: 'تعذر حفظ جلسة المستخدم على الجهاز.');
    }
    SessionExpiryController.instance.reset();
    return AuthUser.fromJson(userJson);
  }

  Future<void> logout() async {
    try {
      await _apiClient.post(AppConstants.logoutPath);
    } finally {
      await _tokenStorage.clearToken();
    }
  }
}
