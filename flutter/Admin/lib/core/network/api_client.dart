import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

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

  /// Fetch a protected file from a relative API path using the current token.
  Future<Uint8List> getBytes(String path) async {
    return _send(() async {
      final response = await _client.get(_uri(path), headers: await _headers()).timeout(AppConstants.apiTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        _parse(response); // throws an ApiException, including on unauthorized
        throw ApiException(message: 'File request failed.', statusCode: response.statusCode);
      }
      return response.bodyBytes;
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
    final normalizedBase = _baseUrl.endsWith('/')
        ? _baseUrl.substring(0, _baseUrl.length - 1)
        : _baseUrl;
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

  Future<T> _send<T>(
    Future<T> Function() request, {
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
      AppConstants.adminLoginPath.toLowerCase(),
      AppConstants.adminLogoutPath.toLowerCase(),
      AppConstants.adminMePath.toLowerCase(),
    };
    return !ignored.any(normalized.startsWith);
  }

  Map<String, dynamic> _parse(http.Response response) {
    Map<String, dynamic> payload;
    try {
      final decoded = jsonDecode(response.body);
      payload = decoded is Map<String, dynamic>
          ? decoded
          : <String, dynamic>{'data': decoded};
    } catch (_) {
      throw ApiException(
        message: 'Invalid response from server.',
        statusCode: response.statusCode,
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = payload['message']?.toString() ?? 'Request failed.';
      final errors = payload['errors'] is Map<String, dynamic>
          ? payload['errors'] as Map<String, dynamic>
          : null;
      throw ApiException(
        message: message,
        statusCode: response.statusCode,
        errors: errors,
      );
    }

    return payload;
  }

  void dispose() => _client.close();
}
