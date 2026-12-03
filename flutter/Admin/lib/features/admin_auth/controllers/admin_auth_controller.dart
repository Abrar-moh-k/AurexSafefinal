import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../../auth/models/auth_user.dart';
import '../services/admin_auth_service.dart';

enum AdminAuthStatus { idle, checking, loading, authenticated, unauthenticated, error }

class AdminAuthController extends ChangeNotifier {
  AdminAuthController({AdminAuthService? service}) : _service = service ?? AdminAuthService();
  final AdminAuthService _service;
  AdminAuthStatus status = AdminAuthStatus.idle;
  AuthUser? user;
  String? errorMessage;

  bool get isLoading => status == AdminAuthStatus.loading || status == AdminAuthStatus.checking;

  Future<void> checkSession() async {
    status = AdminAuthStatus.checking;
    errorMessage = null;
    notifyListeners();
    try {
      final result = await _service.check();
      user = result.user;
      status = result.authenticated ? AdminAuthStatus.authenticated : AdminAuthStatus.unauthenticated;
    } on ApiException catch (error) {
      errorMessage = error.message;
      status = AdminAuthStatus.error;
    } catch (_) {
      errorMessage = 'تعذر التحقق من جلسة الأدمن.';
      status = AdminAuthStatus.error;
    }
    notifyListeners();
  }

  Future<bool> login({required String email, required String password}) async {
    status = AdminAuthStatus.loading;
    errorMessage = null;
    notifyListeners();
    try {
      user = await _service.login(email: email, password: password);
      status = AdminAuthStatus.authenticated;
      notifyListeners();
      return true;
    } on ApiException catch (error) {
      errorMessage = error.message;
    } catch (_) {
      errorMessage = 'تعذر الاتصال بخادم الأدمن.';
    }
    status = AdminAuthStatus.error;
    notifyListeners();
    return false;
  }

  Future<void> logout() async {
    await _service.logout();
    user = null;
    status = AdminAuthStatus.unauthenticated;
    notifyListeners();
  }
}
