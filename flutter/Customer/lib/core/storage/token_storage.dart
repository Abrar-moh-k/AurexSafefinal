import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class TokenStorage {
  TokenStorage({FlutterSecureStorage? storage, String key = _defaultTokenKey})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            ),
        _tokenKey = key;

  static const _defaultTokenKey = 'aurexsafe_customer_access_token';
  static final Map<String, String> _memoryCache = <String, String>{};

  final FlutterSecureStorage _storage;
  final String _tokenKey;

  Future<String?> readToken() async {
    final cached = _memoryCache[_tokenKey];
    if (cached != null && cached.isNotEmpty) {
      return cached;
    }
    try {
      final stored = (await _storage.read(key: _tokenKey))?.trim();
      if (stored != null && stored.isNotEmpty) {
        _memoryCache[_tokenKey] = stored;
        return stored;
      }
      return null;
    } catch (_) {
      return _memoryCache[_tokenKey];
    }
  }

  Future<void> saveToken(String token) async {
    final cleaned = token.trim();
    if (cleaned.isEmpty) {
      throw StateError('Cannot persist an empty access token.');
    }
    _memoryCache[_tokenKey] = cleaned;
    try {
      await _storage.write(key: _tokenKey, value: cleaned);
    } catch (_) {
      try {
        await _storage.delete(key: _tokenKey);
        await _storage.write(key: _tokenKey, value: cleaned);
      } catch (_) {
        // Keep session alive via _memoryCache even if emulator keystore is unavailable.
      }
    }
  }

  Future<void> clearToken() async {
    _memoryCache.remove(_tokenKey);
    try {
      await _storage.delete(key: _tokenKey);
    } catch (_) {
      // Best-effort clear; local logout must not crash on storage errors.
    }
  }
}
