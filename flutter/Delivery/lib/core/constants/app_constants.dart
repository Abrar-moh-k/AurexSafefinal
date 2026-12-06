import 'package:flutter/foundation.dart';

class AppConstants {
  const AppConstants._();

  static const appName = 'AurexSafe Delivery';
  static const tokenKey = 'aurexsafe_delivery_access_token';
  static const String _envApiBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const String _envLanHost = String.fromEnvironment('LAN_HOST');

  static String get defaultApiBaseUrl {
    if (_envApiBaseUrl.isNotEmpty) return _envApiBaseUrl;
    if (_envLanHost.isNotEmpty) return 'http://$_envLanHost:8000/api';
    if (kReleaseMode) {
      throw StateError('Release builds require --dart-define=API_BASE_URL=https://...');
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000/api';
    }
    return 'http://127.0.0.1:8000/api';
  }
  static String validateApiBaseUrl(String value) {
    final uri = Uri.tryParse(value);
    if (kReleaseMode && (uri == null || uri.scheme != 'https')) {
      throw StateError('Release builds require an HTTPS API_BASE_URL.');
    }
    return value;
  }

  // Delivery App Identity (matching reference mockup):
  // Pure White + Soft Lilac (#D6CCFA) + Mint Green (#B6F2CF) + Matte Charcoal (#262629)
  static const primaryColorValue = 0xFF262629; // Matte Charcoal
  static const goldColorValue = 0xFFD6CCFA; // Soft Lilac
  static const paleLavenderValue = 0xFFEEEAFC; // Pale Lavender
  static const mintGreenValue = 0xFFB6F2CF; // Mint Green
  static const offWhiteValue = 0xFFFFFFFF; // Crisp White Surface
}
