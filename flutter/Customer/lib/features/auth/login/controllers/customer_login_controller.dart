import 'package:flutter/foundation.dart';

import '../../../../core/network/api_client.dart';
import '../../models/auth_user.dart';
import '../models/login_state.dart';
import '../services/customer_login_service.dart';

class CustomerLoginController extends ChangeNotifier {
  CustomerLoginController({CustomerLoginService? service}) : _service = service ?? CustomerLoginService();

  final CustomerLoginService _service;

  LoginState state = const LoginState();
  AuthUser? user;

  Future<bool> login({
    required String email,
    required String password,
    required bool rememberMe,
  }) async {
    if (state.status == LoginStatus.loading) return false;

    clearError();

    final fieldErrors = <String, String>{};
    final normalizedEmail = email.trim();

    if (normalizedEmail.isEmpty) {
      fieldErrors['email'] = 'Please enter your email.';
    } else if (!_isValidEmail(normalizedEmail)) {
      fieldErrors['email'] = 'Please enter a valid email.';
    }

    if (password.isEmpty) {
      fieldErrors['password'] = 'Please enter your password.';
    }

    if (fieldErrors.isNotEmpty) {
      state = LoginState(
        status: LoginStatus.error,
        message: 'Please check your information.',
        fieldErrors: fieldErrors,
      );
      notifyListeners();
      return false;
    }

    state = const LoginState(status: LoginStatus.loading);
    notifyListeners();

    try {
      user = await _service.login(
        email: normalizedEmail,
        password: password,
        rememberMe: rememberMe,
      );
      state = const LoginState(status: LoginStatus.success);
      notifyListeners();
      return true;
    } on ApiException catch (apiError) {
      final fieldApiErrors = <String, String>{};
      apiError.errors?.forEach((key, value) {
        if (value is List && value.isNotEmpty) {
          fieldApiErrors[key] = value.first.toString();
        } else if (value != null) {
          fieldApiErrors[key] = value.toString();
        }
      });

      state = LoginState(
        status: LoginStatus.error,
        message: _friendlyMessage(apiError),
        fieldErrors: fieldApiErrors,
      );
      notifyListeners();
      return false;
    } catch (_) {
      state = const LoginState(
        status: LoginStatus.error,
        message: 'An unexpected error occurred. Please try again.',
      );
      notifyListeners();
      return false;
    }
  }

  void clearError() {
    if (state.status != LoginStatus.error) return;
    state = const LoginState();
    notifyListeners();
  }

  bool _isValidEmail(String value) {
    return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value);
  }

  String _friendlyMessage(ApiException error) {
    if (error.statusCode == 401) return 'Invalid email or password.';
    if (error.statusCode == 403) {
      return 'Your account has been deactivated. Please contact support.';
    }
    if (error.statusCode == 422) return 'Please check your information.';
    return error.message;
  }
}
