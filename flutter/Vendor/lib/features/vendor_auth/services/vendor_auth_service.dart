import '../../../core/auth/session_expiry_controller.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/token_storage.dart';
import '../../auth/models/auth_user.dart';
import '../models/vendor_auth_models.dart';

class VendorAuthService {
  VendorAuthService({ApiClient? apiClient, TokenStorage? tokenStorage})
      : _tokenStorage = tokenStorage ?? TokenStorage(key: AppConstants.vendorTokenStorageKey),
        _apiClient = apiClient ?? ApiClient(tokenStorage: tokenStorage ?? TokenStorage(key: AppConstants.vendorTokenStorageKey));

  final ApiClient _apiClient;
  final TokenStorage _tokenStorage;

  Future<VendorAuthSession> login({required String email, required String password}) async {
    try {
      final payload = await _apiClient.post(
        AppConstants.vendorLoginPath,
        body: {'email': email.trim().toLowerCase(), 'password': password},
      );
      final dataMap = _map(payload['data']);
      final token = payload['token']?.toString() ??
          payload['access_token']?.toString() ??
          dataMap['token']?.toString() ??
          dataMap['access_token']?.toString();
      final user = _map(payload['user'] ?? dataMap['user']);
      final vendor = VendorAccount.fromJson(_map(payload['vendor'] ?? dataMap['vendor']));
      if (token == null || token.trim().isEmpty || user.isEmpty) {
        throw const ApiException(message: 'استجابة تسجيل دخول التاجر غير صالحة.');
      }
      await _tokenStorage.saveToken(token);
      SessionExpiryController.instance.reset();
      return VendorAuthSession(user: AuthUser.fromJson(user), vendor: vendor, token: token);
    } on ApiException catch (error) {
      // Non-active vendors receive 403 on /vendor/login with onboarding_token so they can complete KYB
      final errPayload = error.payload;
      final onboardingToken = errPayload?['onboarding_token']?.toString();
      if (error.statusCode == 403 && onboardingToken != null && onboardingToken.isNotEmpty) {
        await _tokenStorage.saveToken(onboardingToken);
        SessionExpiryController.instance.reset();
        final me = await _apiClient.get(AppConstants.vendorMePath);
        return VendorAuthSession(
          user: AuthUser.fromJson(_map(me['user'])),
          vendor: VendorAccount.fromJson(_map(me['vendor'])),
          token: onboardingToken,
          isOnboardingToken: true,
        );
      }
      rethrow;
    }
  }

  Future<VendorAuthSession> loginForOnboarding({required String email, required String password}) async {
    final payload = await _apiClient.post(
      AppConstants.vendorOnboardingLoginPath,
      body: {'email': email.trim().toLowerCase(), 'password': password},
    );
    final dataMap = _map(payload['data']);
    final token = dataMap['onboarding_token']?.toString() ?? dataMap['token']?.toString();
    final user = _map(dataMap['user']);
    final vendor = VendorAccount.fromJson(_map(dataMap['vendor']));
    if (token == null || token.trim().isEmpty) {
      throw const ApiException(message: 'تعذر استخراج جلسة التوثيق.');
    }
    await _tokenStorage.saveToken(token);
    SessionExpiryController.instance.reset();
    return VendorAuthSession(
      user: AuthUser.fromJson(user),
      vendor: vendor,
      token: token,
      isOnboardingToken: !vendor.isActive,
    );
  }

  Future<VendorAuthSession> checkSession() async {
    final token = await _tokenStorage.readToken();
    if (token == null || token.isEmpty) {
      throw const ApiException(message: 'لا توجد جلسة تاجر.', statusCode: 401);
    }
    final payload = await _apiClient.get(AppConstants.vendorMePath);
    final user = _map(payload['user']);
    if (user.isEmpty) {
      throw const ApiException(message: 'بيانات جلسة التاجر غير صالحة.');
    }
    final vendor = VendorAccount.fromJson(_map(payload['vendor']));
    return VendorAuthSession(
      user: AuthUser.fromJson(user),
      vendor: vendor,
      token: token,
      isOnboardingToken: !vendor.isActive,
    );
  }

  Future<VendorAuthSession> register({required Map<String, dynamic> body}) async {
    final payload = await _apiClient.post(AppConstants.vendorRegisterPath, body: body);
    final dataMap = _map(payload['data']);
    final onboardingToken = dataMap['onboarding_token']?.toString();
    final user = _map(dataMap['user']);
    final vendor = VendorAccount.fromJson(_map(dataMap['vendor']));
    if (onboardingToken != null && onboardingToken.trim().isNotEmpty) {
      await _tokenStorage.saveToken(onboardingToken);
      SessionExpiryController.instance.reset();
    }
    return VendorAuthSession(
      user: AuthUser.fromJson(user),
      vendor: vendor,
      token: onboardingToken,
      isOnboardingToken: true,
    );
  }

  Future<void> forgotPassword(String email) async {
    await _apiClient.post(AppConstants.vendorForgotPasswordPath, body: {'email': email.trim().toLowerCase()});
  }

  Future<void> verifyResetCode({required String email, required String code}) async {
    await _apiClient.post(
      AppConstants.vendorVerifyResetCodePath,
      body: {'email': email.trim().toLowerCase(), 'code': code.trim()},
    );
  }

  Future<void> resetPassword({
    required String email,
    required String code,
    required String password,
    required String confirmation,
  }) async {
    await _apiClient.post(
      AppConstants.vendorResetPasswordPath,
      body: {
        'email': email.trim().toLowerCase(),
        'code': code.trim(),
        'new_password': password,
        'new_password_confirmation': confirmation,
      },
    );
  }

  Future<void> logout() async {
    try {
      await _apiClient.post(AppConstants.vendorLogoutPath);
    } catch (_) {
      // Ignore logout network error while clearing local token
    } finally {
      await _tokenStorage.clearToken();
    }
  }

  Map<String, dynamic> _map(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};
}
