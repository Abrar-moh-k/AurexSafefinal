import 'package:flutter/foundation.dart';

import '../../../../core/network/api_client.dart';
import '../models/forgot_password_state.dart';
import '../services/customer_forgot_password_service.dart';

class CustomerForgotPasswordController extends ChangeNotifier {
  CustomerForgotPasswordController({CustomerForgotPasswordService? service})
      : _service = service ?? CustomerForgotPasswordService();

  final CustomerForgotPasswordService _service;

  ForgotPasswordState state = const ForgotPasswordState();

  Future<bool> requestReset({required String email}) async {
    if (state.status == ForgotPasswordStatus.loading) return false;

    final normalizedEmail = email.trim();

    if (normalizedEmail.isEmpty) {
      state = const ForgotPasswordState(
        status: ForgotPasswordStatus.error,
        message: 'Email is required.',
      );
      notifyListeners();
      return false;
    }

    if (!_isValidEmail(normalizedEmail)) {
      state = const ForgotPasswordState(
        status: ForgotPasswordStatus.error,
        message: 'Invalid email format.',
      );
      notifyListeners();
      return false;
    }

    state = const ForgotPasswordState(status: ForgotPasswordStatus.loading);
    notifyListeners();

    try {
      final message = await _service.requestReset(email: normalizedEmail);
      state = ForgotPasswordState(
        status: ForgotPasswordStatus.success,
        message: message,
      );
      notifyListeners();
      return true;
    } on ApiException catch (error) {
      state = ForgotPasswordState(
        status: ForgotPasswordStatus.error,
        message: error.message,
      );
      notifyListeners();
      return false;
    }
  }

  bool _isValidEmail(String value) {
    return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value);
  }
}
