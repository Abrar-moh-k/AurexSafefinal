import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Single source of truth for the customer app locale.
///
/// The locally stored preference is authoritative: it is restored on launch and
/// is never overwritten by the backend setting once the user has made an
/// explicit choice. This is what keeps the chosen language (and the matching
/// RTL/LTR direction) stable across app restarts instead of snapping back to
/// the default.
class AppLocaleController extends ChangeNotifier {
  AppLocaleController._();

  static final AppLocaleController instance = AppLocaleController._();

  static const _storage = FlutterSecureStorage();
  static const _key = 'aurexsafe_customer_locale';

  Locale _locale = const Locale('ar');
  bool _hasStoredChoice = false;

  Locale get locale => _locale;
  bool get isArabic => _locale.languageCode == 'ar';
  bool get hasStoredChoice => _hasStoredChoice;

  Future<void> load() async {
    final value = await _storage.read(key: _key);
    _hasStoredChoice = value == 'en' || value == 'ar';
    _locale = value == 'en' ? const Locale('en') : const Locale('ar');
    notifyListeners();
  }

  /// Apply a language immediately and persist it locally.
  Future<void> setLanguage(String languageCode) async {
    final code = languageCode == 'en' ? 'en' : 'ar';
    _locale = Locale(code);
    _hasStoredChoice = true;
    await _storage.write(key: _key, value: code);
    notifyListeners();
  }

  /// Backend-provided language is only a first-run fallback. Once the user has
  /// chosen a language locally, the backend value must not override it.
  Future<void> setFromBackend(String? languageCode) async {
    if (_hasStoredChoice) {
      return;
    }
    if (languageCode == 'ar' || languageCode == 'en') {
      await setLanguage(languageCode!);
    }
  }
}
