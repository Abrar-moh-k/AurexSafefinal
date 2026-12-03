import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../constants/app_constants.dart';

class TokenStorage {
  TokenStorage({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  static final Map<String, String> _memoryCache = <String, String>{};
  final FlutterSecureStorage _storage;

  Future<String?> read() async {
    final cached = _memoryCache[AppConstants.tokenKey];
    if (cached != null && cached.isNotEmpty) {
      return cached;
    }
    try {
      final stored = (await _storage.read(key: AppConstants.tokenKey))?.trim();
      if (stored != null && stored.isNotEmpty) {
        _memoryCache[AppConstants.tokenKey] = stored;
        return stored;
      }
      return null;
    } catch (_) {
      return _memoryCache[AppConstants.tokenKey];
    }
  }

  Future<void> save(String token) async {
    final cleaned = token.trim();
    if (cleaned.isEmpty) return;
    _memoryCache[AppConstants.tokenKey] = cleaned;
    try {
      await _storage.write(key: AppConstants.tokenKey, value: cleaned);
    } catch (_) {
      try {
        await _storage.delete(key: AppConstants.tokenKey);
        await _storage.write(key: AppConstants.tokenKey, value: cleaned);
      } catch (_) {}
    }
  }

  Future<void> clear() async {
    _memoryCache.remove(AppConstants.tokenKey);
    try {
      await _storage.delete(key: AppConstants.tokenKey);
    } catch (_) {}
  }
}
