import 'package:flutter/foundation.dart';

import '../../../../core/network/api_client.dart';
import '../models/register_state.dart';
import '../models/register_result.dart';
import '../services/customer_register_service.dart';

class CustomerRegisterController extends ChangeNotifier {
  CustomerRegisterController({CustomerRegisterService? service})
      : _service = service ?? CustomerRegisterService();

  final CustomerRegisterService _service;

  RegisterState state = const RegisterState();
  RegisterResult? result;

  Future<bool> register({
    required String name,
    required String email,
    required String phone,
    required String password,
    required String passwordConfirmation,
    required bool termsAccepted,
  }) async {
    if (state.status == RegisterStatus.loading) return false;

    final errors = <String, String>{};
    final normalizedName = name.trim();
    final normalizedEmail = email.trim();
    final normalizedPhone = phone.trim();

    if (normalizedName.isEmpty) {
      errors['name'] = 'Full name is required.';
    } else if (normalizedName.length < 2) {
      errors['name'] = 'Full name is too short.';
    }

    if (normalizedEmail.isEmpty) {
      errors['email'] = 'Email is required.';
    } else if (!_isValidEmail(normalizedEmail)) {
      errors['email'] = 'Email must be valid.';
    }

    if (normalizedPhone.isEmpty) {
      errors['phone'] = 'Phone number is required.';
    } else if (!_isValidPhone(normalizedPhone)) {
      errors['phone'] = 'Phone number is invalid.';
    }

    if (password.length < 8) {
      errors['password'] = 'Password must be at least 8 characters.';
    }

    if (password != passwordConfirmation) {
      errors['password_confirmation'] = 'Passwords do not match.';
    }

    if (!termsAccepted) {
      errors['terms_accepted'] = 'Terms and Privacy Policy must be accepted.';
    }

    if (errors.isNotEmpty) {
      state = RegisterState(
        status: RegisterStatus.error,
        message: 'Please correct the highlighted fields.',
        fieldErrors: errors,
      );
      notifyListeners();
      return false;
    }

    state = const RegisterState(status: RegisterStatus.loading);
    notifyListeners();

    try {
      result = await _service.register(
        name: normalizedName,
        email: normalizedEmail,
        phone: normalizedPhone,
        password: password,
        passwordConfirmation: passwordConfirmation,
        termsAccepted: termsAccepted,
      );
      state = const RegisterState(status: RegisterStatus.success);
      notifyListeners();
      return true;
    } on ApiException catch (error) {
      final fieldErrors = <String, String>{};
      error.errors?.forEach((key, value) {
        if (value is List && value.isNotEmpty) {
          fieldErrors[key] = value.first.toString();
        } else if (value != null) {
          fieldErrors[key] = value.toString();
        }
      });

      state = RegisterState(
        status: RegisterStatus.error,
        message: _friendlyMessage(error),
        fieldErrors: fieldErrors,
      );
      notifyListeners();
      return false;
    } catch (_) {
      state = const RegisterState(
        status: RegisterStatus.error,
        message: 'An unexpected error occurred. Please try again.',
      );
      notifyListeners();
      return false;
    }
  }

  bool _isValidEmail(String value) {
    return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value);
  }

  bool _isValidPhone(String value) {
    return RegExp(r'^[0-9+()\-\s]{7,30}$').hasMatch(value);
  }

  String _friendlyMessage(ApiException error) {
    if (error.statusCode == 409) return 'Email or phone already exists.';
    if (error.statusCode == 422) return 'Please correct the highlighted fields.';
    return error.message;
  }
}
