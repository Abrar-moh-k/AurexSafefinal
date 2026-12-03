import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/auth_user.dart';
import '../services/auth_service.dart';

enum SplashStatus {
  initial,
  loading,
  authenticated,
  unauthenticated,
  error,
}

class SplashController extends ChangeNotifier {
  SplashController({AuthService? authService})
      : _authService = authService ?? AuthService();

  final AuthService _authService;

  SplashStatus status = SplashStatus.initial;
  AuthUser? user;
  String? errorMessage;

  Future<void> initialize() async {
    if (status == SplashStatus.loading ||
        status == SplashStatus.authenticated ||
        status == SplashStatus.unauthenticated) {
      return;
    }

    status = SplashStatus.loading;
    errorMessage = null;
    notifyListeners();

    final stopwatch = Stopwatch()..start();

    try {
      final result = await _authService.checkCustomerAuthentication();
      final remaining = const Duration(milliseconds: 1200) - stopwatch.elapsed;
      if (remaining > Duration.zero) {
        await Future<void>.delayed(remaining);
      }

      user = result.user;
      status = result.authenticated
          ? SplashStatus.authenticated
          : SplashStatus.unauthenticated;
    } catch (_) {
      status = SplashStatus.error;
      errorMessage = 'تعذر الاتصال بالخادم. تحقق من الإنترنت وحاول مجددًا.';
    }

    notifyListeners();
  }

  Future<void> retry() async {
    status = SplashStatus.initial;
    notifyListeners();
    await initialize();
  }
}
