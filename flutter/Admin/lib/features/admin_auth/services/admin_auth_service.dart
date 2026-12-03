import '../../../core/auth/session_expiry_controller.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/token_storage.dart';
import '../../auth/models/auth_user.dart';

class AdminAuthService {
  AdminAuthService({ApiClient? apiClient, TokenStorage? tokenStorage})
      : _tokenStorage = tokenStorage ?? TokenStorage(key: 'aurexsafe_admin_access_token'),
        _apiClient = apiClient ?? ApiClient(tokenStorage: tokenStorage ?? TokenStorage(key: 'aurexsafe_admin_access_token'));

  final ApiClient _apiClient;
  final TokenStorage _tokenStorage;

  Future<AuthCheckResult> check() async {
    final token = await _tokenStorage.readToken();
    if (token == null || token.isEmpty) return const AuthCheckResult(authenticated: false);
    try {
      final payload = await _apiClient.get(AppConstants.adminMePath);
      final user = payload['user'];
      if (user is! Map<String, dynamic>) {
        await _tokenStorage.clearToken();
        return const AuthCheckResult(authenticated: false);
      }
      final enrichedUser = Map<String, dynamic>.from(user)..['permissions'] = payload['permissions'] is List ? payload['permissions'] : const <String>[];
      return AuthCheckResult(authenticated: true, user: AuthUser.fromJson(enrichedUser));
    } on ApiException catch (error) {
      if (error.isUnauthorized || error.statusCode == 403) {
        await _tokenStorage.clearToken();
        return const AuthCheckResult(authenticated: false);
      }
      rethrow;
    }
  }

  Future<AuthUser> login({required String email, required String password}) async {
    final payload = await _apiClient.post(AppConstants.adminLoginPath, body: {'email': email.trim().toLowerCase(), 'password': password});
    final dataMap = payload['data'] is Map ? Map<String, dynamic>.from(payload['data'] as Map) : null;
    final token = payload['token']?.toString() ??
        payload['access_token']?.toString() ??
        dataMap?['token']?.toString() ??
        dataMap?['access_token']?.toString();
    final user = payload['user'] ?? dataMap?['user'];
    if (token == null || token.trim().isEmpty || user is! Map<String, dynamic>) throw const ApiException(message: 'استجابة تسجيل دخول الأدمن غير صالحة.');
    await _tokenStorage.saveToken(token);
    final persisted = await _tokenStorage.readToken();
    if (persisted == null || persisted.isEmpty) {
      throw const ApiException(message: 'تعذر حفظ جلسة الإدارة.');
    }
    SessionExpiryController.instance.reset();
    final enrichedUser = Map<String, dynamic>.from(user)..['permissions'] = payload['permissions'] is List ? payload['permissions'] : const <String>[];
    return AuthUser.fromJson(enrichedUser);
  }

  Future<void> logout() async {
    try {
      await _apiClient.post(AppConstants.adminLogoutPath);
    } finally {
      await _tokenStorage.clearToken();
    }
  }
}

class AuthCheckResult {
  const AuthCheckResult({required this.authenticated, this.user});
  final bool authenticated;
  final AuthUser? user;
}
