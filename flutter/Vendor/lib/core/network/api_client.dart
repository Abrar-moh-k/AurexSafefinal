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
    this.payload,
  });

  final String message;
  final int? statusCode;
  final Map<String, dynamic>? errors;
  final Map<String, dynamic>? payload;

  bool get isUnauthorized => statusCode == 401;

  String get detailedMessage {
    if (errors == null || errors!.isEmpty) return message;
    final lines = <String>[];
    for (final entry in errors!.entries) {
      final val = entry.value;
      if (val is List && val.isNotEmpty) {
        lines.add(val.first.toString());
      } else if (val != null) {
        lines.add(val.toString());
      }
    }
    return lines.isEmpty ? message : lines.join('\n');
  }

  @override
  String toString() => 'ApiException($statusCode): $message';
}

class ApiClient {
  ApiClient({http.Client? client, TokenStorage? tokenStorage, String? baseUrl})
      : _client = client ?? http.Client(),
        _tokenStorage = tokenStorage ?? TokenStorage(key: AppConstants.vendorTokenStorageKey),
        _baseUrl = AppConstants.validateApiBaseUrl(baseUrl ?? AppConstants.apiBaseUrl);

  final http.Client _client;
  final TokenStorage _tokenStorage;
  final String _baseUrl;

  String get baseUrl => _baseUrl;

  Future<Map<String, dynamic>> get(String path) async {
    return _send(() async {
      final response = await _client.get(_uri(path), headers: await _headers()).timeout(AppConstants.apiTimeout);
      return _parse(response);
    }, path: path);
  }

  Future<String> getRawText(String path) async {
    final response = await _client.get(_uri(path), headers: await _headers()).timeout(AppConstants.apiTimeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(message: 'تعذر تنزيل الملف (${response.statusCode}).', statusCode: response.statusCode);
    }
    return utf8.decode(response.bodyBytes, allowMalformed: true);
  }

  Future<Map<String, dynamic>> post(String path, {Map<String, dynamic>? body}) async {
    return _send(() async {
      final response = await _client
          .post(_uri(path), headers: await _headers(), body: body == null ? null : jsonEncode(body))
          .timeout(AppConstants.apiTimeout);
      return _parse(response);
    }, path: path);
  }

  Future<Map<String, dynamic>> postMultipart(
    String path, {
    String? filePath,
    Uint8List? bytes,
    String? fileName,
    String fieldName = 'file',
    Map<String, String> fields = const {},
  }) async {
    return _send(() async {
      final request = http.MultipartRequest('POST', _uri(path));
      final headers = await _headers();
      headers.remove('Content-Type');
      request.headers.addAll(headers);
      request.fields.addAll(fields);

      if (bytes != null && bytes.isNotEmpty) {
        request.files.add(
          http.MultipartFile.fromBytes(
            fieldName,
            bytes,
            filename: (fileName != null && fileName.trim().isNotEmpty) ? fileName.trim() : 'upload.bin',
          ),
        );
      } else if (filePath != null && filePath.trim().isNotEmpty) {
        request.files.add(await http.MultipartFile.fromPath(fieldName, filePath, filename: fileName));
      } else {
        throw const ApiException(message: 'لم يتم اختيار ملف صالح للرفع.');
      }

      final streamed = await request.send().timeout(AppConstants.apiTimeout);
      return _parse(await http.Response.fromStream(streamed));
    }, path: path);
  }

  Future<Map<String, dynamic>> put(String path, {Map<String, dynamic>? body}) async {
    return _send(() async {
      final response = await _client
          .put(_uri(path), headers: await _headers(), body: body == null ? null : jsonEncode(body))
          .timeout(AppConstants.apiTimeout);
      return _parse(response);
    }, path: path);
  }

  Future<Map<String, dynamic>> delete(String path, {Map<String, dynamic>? body}) async {
    return _send(() async {
      final response = await _client
          .delete(_uri(path), headers: await _headers(), body: body == null ? null : jsonEncode(body))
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

  Future<Map<String, dynamic>> _send(Future<Map<String, dynamic>> Function() request, {required String path}) async {
    final requestToken = await _tokenStorage.readToken();
    try {
      return await request();
    } on TimeoutException {
      throw const ApiException(message: 'انتهت مهلة الاتصال بالخادم. يرجى المحاولة مرة أخرى.');
    } on ApiException catch (error) {
      if (error.isUnauthorized && _shouldExpireSession(path)) {
        final currentToken = await _tokenStorage.readToken();
        if (requestToken != null && requestToken.isNotEmpty && currentToken == requestToken) {
          await _tokenStorage.clearToken();
          SessionExpiryController.instance.markExpired();
        }
      }
      rethrow;
    } on FormatException {
      throw const ApiException(message: 'استجابة غير متوقعة من الخادم.');
    } catch (_) {
      throw const ApiException(message: 'تعذر الاتصال بالشبكة. تحقق من اتصالك بالإنترنت.');
    }
  }

  bool _shouldExpireSession(String path) {
    final normalized = path.toLowerCase();
    final ignored = <String>[
      AppConstants.vendorLoginPath,
      AppConstants.vendorOnboardingLoginPath,
      AppConstants.vendorRegisterPath,
      AppConstants.vendorForgotPasswordPath,
      AppConstants.vendorVerifyResetCodePath,
      AppConstants.vendorResetPasswordPath,
      AppConstants.vendorMePath,
      AppConstants.vendorLogoutPath,
    ].map((value) => value.toLowerCase());
    return !ignored.any(normalized.startsWith);
  }

  Map<String, dynamic> _parse(http.Response response) {
    Map<String, dynamic> payload;
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes, allowMalformed: true));
      payload = decoded is Map<String, dynamic> ? decoded : <String, dynamic>{'data': decoded};
    } catch (_) {
      throw ApiException(message: 'استجابة غير صالحة من الخادم.', statusCode: response.statusCode);
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = payload['message']?.toString() ?? 'تعذر إتمام الطلب.';
      final errors = payload['errors'] is Map ? Map<String, dynamic>.from(payload['errors'] as Map) : null;
      throw ApiException(
        message: message,
        statusCode: response.statusCode,
        errors: errors,
        payload: payload,
      );
    }
    return payload;
  }

  void dispose() => _client.close();
}
