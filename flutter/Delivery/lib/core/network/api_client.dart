import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../auth/session_expiry_controller.dart';
import '../constants/app_constants.dart';
import '../storage/token_storage.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode, this.payload});

  final String message;
  final int? statusCode;
  final Map<String, dynamic>? payload;

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  String? get errorCode => payload?['code']?.toString();

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({String? baseUrl, TokenStorage? tokenStorage, http.Client? client})
      : baseUrl = AppConstants.validateApiBaseUrl(
            baseUrl ?? AppConstants.defaultApiBaseUrl),
        _tokenStorage = tokenStorage ?? TokenStorage(),
        _httpClient = client;

  final String baseUrl;
  final TokenStorage _tokenStorage;
  // The optional injected client is owned by its caller; production retains
  // the existing one-request clients from package:http.
  final http.Client? _httpClient;
  static const Duration _timeout = Duration(seconds: 15);

  Future<Map<String, dynamic>> get(String path, {bool authenticated = true}) =>
      _send('GET', path, authenticated: authenticated);

  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
  }) =>
      _send('POST', path, body: body, authenticated: authenticated);

  Future<Map<String, dynamic>> put(
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
  }) =>
      _send('PUT', path, body: body, authenticated: authenticated);

  Future<Map<String, dynamic>> delete(
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
  }) =>
      _send('DELETE', path, body: body, authenticated: authenticated);

  String _resolvePath(String path) {
    final normalizedBase = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    var normalizedPath = path.startsWith('/') ? path : '/$path';
    if (normalizedBase.endsWith('/api') && normalizedPath.startsWith('/api/')) {
      normalizedPath = normalizedPath.substring(4);
    }
    return normalizedPath;
  }

  Uri _buildUri(String path) {
    final normalizedBase = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    return Uri.parse('$normalizedBase${_resolvePath(path)}');
  }

  /// Multipart upload using a filesystem path (mobile/desktop).
  Future<Map<String, dynamic>> postMultipart(
    String path, {
    String? filePath,
    Map<String, String> fields = const <String, String>{},
    String fileField = 'file',
  }) async {
    final requestToken = await _tokenStorage.read();
    final normalizedPath = _resolvePath(path);
    final request = http.MultipartRequest('POST', _buildUri(path));
    request.headers.addAll(<String, String>{
      'Accept': 'application/json',
      if (requestToken != null && requestToken.isNotEmpty)
        'Authorization': 'Bearer $requestToken',
    });
    request.fields.addAll(fields);
    if (filePath != null && filePath.isNotEmpty) {
      request.files.add(await http.MultipartFile.fromPath(fileField, filePath));
    }
    late http.Response response;
    try {
      final streamed = await (_httpClient?.send(request) ?? request.send())
          .timeout(const Duration(seconds: 45));
      response = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw const ApiException(
          'انتهت مهلة رفع الملف. تحقق من الاتصال وحاول مجددًا.');
    } catch (_) {
      throw const ApiException('تعذر رفع الملف إلى الخادم.');
    }
    return _decode(response, normalizedPath, requestToken);
  }

  /// Cross-platform multipart upload using file bytes (works on Web + Mobile).
  Future<Map<String, dynamic>> postMultipartBytes(
    String path, {
    required List<int> fileBytes,
    required String fileName,
    Map<String, String> fields = const <String, String>{},
    String fileField = 'file',
  }) async {
    final requestToken = await _tokenStorage.read();
    final normalizedPath = _resolvePath(path);
    final request = http.MultipartRequest('POST', _buildUri(path));
    request.headers.addAll(<String, String>{
      'Accept': 'application/json',
      if (requestToken != null && requestToken.isNotEmpty)
        'Authorization': 'Bearer $requestToken',
    });
    request.fields.addAll(fields);
    request.files.add(
        http.MultipartFile.fromBytes(fileField, fileBytes, filename: fileName));
    late http.Response response;
    try {
      final streamed = await (_httpClient?.send(request) ?? request.send())
          .timeout(const Duration(seconds: 45));
      response = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw const ApiException(
          'انتهت مهلة رفع الملف. تحقق من الاتصال وحاول مجددًا.');
    } catch (_) {
      throw const ApiException('تعذر رفع الملف إلى الخادم.');
    }
    return _decode(response, normalizedPath, requestToken);
  }

  bool _shouldExpireSession(String path) {
    final normalized = path.toLowerCase();
    const ignored = <String>{
      '/delivery/login',
      '/delivery/register',
      '/delivery/me',
      '/delivery/logout',
      '/delivery/forgot-password',
      '/delivery/verify-reset-code',
      '/delivery/reset-password',
    };
    return !ignored.any(normalized.startsWith);
  }

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
  }) async {
    final requestToken = authenticated ? await _tokenStorage.read() : null;
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      if (requestToken != null && requestToken.isNotEmpty)
        'Authorization': 'Bearer $requestToken',
    };
    final normalizedPath = _resolvePath(path);
    final uri = _buildUri(path);
    late http.Response response;
    try {
      if (method == 'GET') {
        response = await (_httpClient?.get(uri, headers: headers) ??
                http.get(uri, headers: headers))
            .timeout(_timeout);
      } else if (method == 'PUT') {
        final encoded = jsonEncode(body ?? <String, dynamic>{});
        response =
            await (_httpClient?.put(uri, headers: headers, body: encoded) ??
                    http.put(uri, headers: headers, body: encoded))
                .timeout(_timeout);
      } else if (method == 'DELETE') {
        final encoded = jsonEncode(body ?? <String, dynamic>{});
        response =
            await (_httpClient?.delete(uri, headers: headers, body: encoded) ??
                    http.delete(uri, headers: headers, body: encoded))
                .timeout(_timeout);
      } else {
        final encoded = jsonEncode(body ?? <String, dynamic>{});
        response =
            await (_httpClient?.post(uri, headers: headers, body: encoded) ??
                    http.post(uri, headers: headers, body: encoded))
                .timeout(_timeout);
      }
    } on TimeoutException {
      throw const ApiException('انتهت مهلة الاتصال بالخادم. حاول مرة أخرى.');
    } catch (_) {
      throw const ApiException(
          'تعذر الوصول إلى الخادم. تحقق من اتصال الشبكة وحاول مجددًا.');
    }

    return _decode(response, normalizedPath, requestToken);
  }

  Future<Map<String, dynamic>> _decode(
    http.Response response,
    String normalizedPath,
    String? requestToken,
  ) async {
    Map<String, dynamic> payload = <String, dynamic>{};
    if (response.body.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) payload = decoded;
      } catch (_) {
        throw ApiException('استجابة غير صالحة من الخادم.',
            statusCode: response.statusCode);
      }
    }

    if (response.statusCode == 401 && _shouldExpireSession(normalizedPath)) {
      final currentToken = await _tokenStorage.read();
      if (requestToken != null &&
          requestToken.isNotEmpty &&
          currentToken == requestToken) {
        await _tokenStorage.clear();
        SessionExpiryController.instance.markExpired();
      }
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      String? detailedError;
      final errors = payload['errors'];
      if (errors is Map) {
        for (final entry in errors.values) {
          if (entry is List && entry.isNotEmpty) {
            detailedError = entry.first.toString();
            break;
          } else if (entry != null) {
            detailedError = entry.toString();
            break;
          }
        }
      }
      throw ApiException(
        detailedError ??
            payload['message']?.toString() ??
            'حدث خطأ أثناء معالجة الطلب.',
        statusCode: response.statusCode,
        payload: payload,
      );
    }
    return payload;
  }
}
