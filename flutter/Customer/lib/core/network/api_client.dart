import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../auth/session_expiry_controller.dart';
import '../constants/app_constants.dart';
import '../storage/token_storage.dart';

class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
    this.errors,
  });

  final String message;
  final int? statusCode;
  final Map<String, dynamic>? errors;

  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => 'ApiException($statusCode): $message';
}

class ApiClient {
  ApiClient({
    http.Client? client,
    TokenStorage? tokenStorage,
    String? baseUrl,
  })  : _client = client ?? http.Client(),
        _tokenStorage = tokenStorage ?? TokenStorage(),
        _baseUrl = AppConstants.validateApiBaseUrl(baseUrl ?? AppConstants.apiBaseUrl);

  final http.Client _client;
  final TokenStorage _tokenStorage;
  final String _baseUrl;

  /// The configured API environment is part of durable payment intent scope.
  String get baseUrl => _baseUrl;

  Future<Map<String, dynamic>> get(String path) async {
    return _send(() async {
      final response = await _client
          .get(
            _uri(path),
            headers: await _headers(),
          )
          .timeout(AppConstants.apiTimeout);
      return _parse(response);
    }, path: path);
  }

  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    return _send(() async {
      final response = await _client
          .post(
            _uri(path),
            headers: await _headers(),
            body: body == null ? null : jsonEncode(body),
          )
          .timeout(AppConstants.apiTimeout);
      return _parse(response);
    }, path: path);
  }

  Future<Map<String, dynamic>> postMultipart(
    String path, {
    required String filePath,
    String fieldName = 'file',
    Map<String, String> fields = const {},
  }) async {
    return _send(() async {
      final request = http.MultipartRequest('POST', _uri(path));
      final headers = await _headers();
      headers.remove('Content-Type');
      request.headers.addAll(headers);
      request.fields.addAll(fields);
      request.files.add(await http.MultipartFile.fromPath(fieldName, filePath));
      final streamed = await request.send().timeout(AppConstants.apiTimeout);
      return _parse(await http.Response.fromStream(streamed));
    }, path: path);
  }

  Future<Map<String, dynamic>> put(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    return _send(() async {
      final response = await _client
          .put(
            _uri(path),
            headers: await _headers(),
            body: body == null ? null : jsonEncode(body),
          )
          .timeout(AppConstants.apiTimeout);
      return _parse(response);
    }, path: path);
  }

  Future<Map<String, dynamic>> delete(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    return _send(() async {
      final response = await _client
          .delete(
            _uri(path),
            headers: await _headers(),
            body: body == null ? null : jsonEncode(body),
          )
          .timeout(AppConstants.apiTimeout);
      return _parse(response);
    }, path: path);
  }

  Uri _uri(String path) {
    final normalizedBase = _baseUrl.endsWith('/') ? _baseUrl.substring(0, _baseUrl.length - 1) : _baseUrl;
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$normalizedBase$normalizedPath');
  }

  Future<Map<String, String>> _headers() async {
    final token = await _tokenStorage.readToken();
    return {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  Future<Map<String, dynamic>> _send(
    Future<Map<String, dynamic>> Function() request, {
    required String path,
  }) async {
    final requestToken = await _tokenStorage.readToken();
    try {
      return await request();
    } on TimeoutException {
      throw const ApiException(message: 'Request timed out.');
    } on ApiException catch (error) {
      if (error.isUnauthorized && _shouldExpireSession(path)) {
        final currentToken = await _tokenStorage.readToken();
        if (requestToken != null &&
            requestToken.isNotEmpty &&
            currentToken == requestToken) {
          await _tokenStorage.clearToken();
          SessionExpiryController.instance.markExpired();
        }
      }
      rethrow;
    } on FormatException {
      throw const ApiException(message: 'Invalid response from server.');
    } catch (_) {
      throw const ApiException(message: 'No internet connection.');
    }
  }

  bool _shouldExpireSession(String path) {
    final normalized = path.toLowerCase();
    final ignored = <String>{
      AppConstants.loginPath.toLowerCase(),
      AppConstants.customerLoginPath.toLowerCase(),
      AppConstants.registerPath.toLowerCase(),
      AppConstants.customerRegisterPath.toLowerCase(),
      AppConstants.customerForgotPasswordPath.toLowerCase(),
      AppConstants.customerResetPasswordPath.toLowerCase(),
      AppConstants.customerAuthCheckPath.toLowerCase(),
      AppConstants.logoutPath.toLowerCase(),
    };
    return !ignored.any(normalized.startsWith);
  }

  Map<String, dynamic> _parse(http.Response response) {
    Map<String, dynamic> payload;
    try {
      final decoded = jsonDecode(response.body);
      payload = decoded is Map<String, dynamic> ? decoded : <String, dynamic>{'data': decoded};
    } catch (_) {
      throw ApiException(
        message: 'Invalid response from server.',
        statusCode: response.statusCode,
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final rawMessage = payload['message']?.toString() ?? 'Request failed.';
      final message = _sanitizeServerMessage(rawMessage);
      final errors = payload['errors'] is Map<String, dynamic> ? payload['errors'] as Map<String, dynamic> : null;
      throw ApiException(
        message: message,
        statusCode: response.statusCode,
        errors: errors,
      );
    }

    return payload;
  }

  /// Server exceptions (e.g. `SQLSTATE[42S22]: Column not found ...`) must never
  /// reach the customer UI. Anything that looks like an internal error message
  /// is replaced by a human readable Arabic one; the raw text is still kept in
  /// the debug log so developers can see it while developing.
  static String _sanitizeServerMessage(String message) {
    final lower = message.toLowerCase();
    final looksTechnical = lower.contains('sqlstate') ||
        lower.contains('unknown column') ||
        lower.contains('stack trace') ||
        lower.contains('base table or view not found') ||
        lower.contains('undefined column') ||
        lower.contains('undefined index') ||
        lower.contains('call to a member function') ||
        lower.contains('syntax error') ||
        lower.contains('htmlspecialchars');
    if (!looksTechnical) return message;
    assert(() {
      // ignore: avoid_print
      print('[ApiClient] suppressed technical error: $message');
      return true;
    }());
    return 'تعذر إكمال العملية بسبب خطأ داخلي في الخادم. أعد المحاولة، وإن استمرت المشكلة تواصل مع الدعم.';
  }

  void dispose() => _client.close();
}
