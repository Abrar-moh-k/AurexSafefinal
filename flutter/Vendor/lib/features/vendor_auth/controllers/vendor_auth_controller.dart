import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../models/vendor_auth_models.dart';
import '../services/vendor_auth_service.dart';

enum VendorAuthStatus {
  idle,
  checking,
  loading,
  authenticated,
  pendingApproval,
  rejected,
  suspended,
  unauthenticated,
  error,
}

class VendorAuthController extends ChangeNotifier {
  VendorAuthController({VendorAuthService? service}) : _service = service ?? VendorAuthService();

  final VendorAuthService _service;
  VendorAuthStatus status = VendorAuthStatus.idle;
  VendorAuthSession? session;
  VendorAccount? vendor;
  String? errorMessage;
  String? infoMessage;

  bool get isLoading => status == VendorAuthStatus.loading || status == VendorAuthStatus.checking;
  bool get isAuthenticated => status == VendorAuthStatus.authenticated && session != null;

  Future<void> checkSession() async {
    if (status == VendorAuthStatus.checking || status == VendorAuthStatus.loading) return;
    status = VendorAuthStatus.checking;
    errorMessage = null;
    notifyListeners();
    try {
      session = await _service.checkSession();
      vendor = session!.vendor;
      status = _statusForVendor(vendor!);
    } on ApiException catch (error) {
      errorMessage = error.statusCode == 401 ? null : error.detailedMessage;
      status = VendorAuthStatus.unauthenticated;
    } catch (_) {
      errorMessage = 'تعذر التحقق من جلسة التاجر.';
      status = VendorAuthStatus.error;
    }
    notifyListeners();
  }

  Future<bool> login({required String email, required String password}) async {
    if (isLoading) return false;
    _begin();
    try {
      session = await _service.login(email: email, password: password);
      vendor = session!.vendor;
      status = _statusForVendor(vendor!);
      if (status != VendorAuthStatus.authenticated) {
        infoMessage = vendor!.statusLabel;
      }
      notifyListeners();
      return status == VendorAuthStatus.authenticated;
    } on ApiException catch (error) {
      errorMessage = error.detailedMessage;
      status = _statusForApiError(error);
    } catch (_) {
      errorMessage = 'تعذر الاتصال بخادم التاجر.';
      status = VendorAuthStatus.error;
    }
    notifyListeners();
    return false;
  }

  Future<bool> register({required Map<String, dynamic> body}) async {
    if (isLoading) return false;
    _begin();
    try {
      session = await _service.register(body: body);
      vendor = session!.vendor;
      infoMessage = 'تم إنشاء الحساب بنجاح. يرجى استكمال ملف التوثيق التجاري (KYB).';
      status = VendorAuthStatus.pendingApproval;
      notifyListeners();
      return true;
    } on ApiException catch (error) {
      errorMessage = error.detailedMessage;
      status = _statusForApiError(error);
    } catch (_) {
      errorMessage = 'تعذر إرسال طلب التسجيل.';
      status = VendorAuthStatus.error;
    }
    notifyListeners();
    return false;
  }

  Future<String?> forgotPassword(String email) async {
    try {
      await _service.forgotPassword(email);
      return null;
    } on ApiException catch (error) {
      return error.detailedMessage;
    } catch (_) {
      return 'تعذر إرسال رمز التحقق.';
    }
  }

  Future<String?> verifyResetCode({required String email, required String code}) async {
    try {
      await _service.verifyResetCode(email: email, code: code);
      return null;
    } on ApiException catch (error) {
      return error.detailedMessage;
    } catch (_) {
      return 'تعذر التحقق من الرمز.';
    }
  }

  Future<String?> resetPassword({
    required String email,
    required String code,
    required String password,
    required String confirmation,
  }) async {
    try {
      await _service.resetPassword(
        email: email,
        code: code,
        password: password,
        confirmation: confirmation,
      );
      return null;
    } on ApiException catch (error) {
      return error.detailedMessage;
    } catch (_) {
      return 'تعذر تغيير كلمة المرور.';
    }
  }

  Future<void> logout() async {
    if (isLoading) return;
    status = VendorAuthStatus.loading;
    notifyListeners();
    await _service.logout();
    session = null;
    vendor = null;
    status = VendorAuthStatus.unauthenticated;
    notifyListeners();
  }

  void clearError() {
    errorMessage = null;
    notifyListeners();
  }

  void _begin() {
    status = VendorAuthStatus.loading;
    errorMessage = null;
    infoMessage = null;
    notifyListeners();
  }

  VendorAuthStatus _statusForVendor(VendorAccount account) => switch (account.status) {
        'active' => VendorAuthStatus.authenticated,
        'pending' => VendorAuthStatus.pendingApproval,
        'rejected' => VendorAuthStatus.rejected,
        'suspended' || 'blocked' => VendorAuthStatus.suspended,
        _ => VendorAuthStatus.pendingApproval,
      };

  VendorAuthStatus _statusForApiError(ApiException error) => switch (error.statusCode) {
        401 => VendorAuthStatus.unauthenticated,
        403 => VendorAuthStatus.pendingApproval,
        _ => VendorAuthStatus.error,
      };
}
