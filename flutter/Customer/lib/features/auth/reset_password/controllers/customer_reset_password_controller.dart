import 'package:flutter/foundation.dart';

import '../../../../core/network/api_client.dart';
import '../models/reset_password_state.dart';
import '../services/customer_reset_password_service.dart';

class CustomerResetPasswordController extends ChangeNotifier {
  CustomerResetPasswordController({CustomerResetPasswordService? service})
      : _service = service ?? CustomerResetPasswordService();

  final CustomerResetPasswordService _service;

  ResetPasswordState state = const ResetPasswordState();

  Future<bool> reset({
    required String email,
    required String token,
    required String newPassword,
    required String confirmPassword,
  }) async {
    if (state.status == ResetPasswordStatus.loading) return false;

    final normalizedEmail = email.trim();
    final normalizedToken = token.trim();

    if (normalizedEmail.isEmpty) {
      return _setError('Email is required.');
    }
    if (normalizedToken.isEmpty) {
      return _setError('Reset link token is missing.');
    }
    if (newPassword.length < 8) {
      return _setError('Password must be at least 8 characters.');
    }
    if (newPassword != confirmPassword) {
      return _setError('Passwords do not match.');
    }

    state = const ResetPasswordState(status: ResetPasswordStatus.loading);
    notifyListeners();

    try {
      final message = await _service.reset(
        email: normalizedEmail,
        token: normalizedToken,
        newPassword: newPassword,
        confirmPassword: confirmPassword,
      );
      state = ResetPasswordState(
        status: ResetPasswordStatus.success,
        message: message,
      );
      notifyListeners();
      return true;
    } on ApiException catch (error) {
      state = ResetPasswordState(
        status: ResetPasswordStatus.error,
        message: error.statusCode == 422
            ? 'The reset link is invalid or has expired.'
            : error.message,
      );
      notifyListeners();
      return false;
    }
  }

  bool _setError(String message) {
    state = ResetPasswordState(
      status: ResetPasswordStatus.error,
      message: message,
    );
    notifyListeners();
    return false;
  }
}
