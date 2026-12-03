import '../../../core/network/api_client.dart';
import '../../../core/storage/token_storage.dart';

/// One measured platform check (database, cache, storage, queue, AI engine…).
class PlatformHealthCheck {
  const PlatformHealthCheck({
    required this.key,
    required this.label,
    required this.status,
    required this.message,
    required this.details,
  });

  final String key;
  final String label;
  final String status;
  final String message;
  final Map<String, dynamic> details;

  bool get isOk => status == 'ok';
  bool get isDown => status == 'down';

  factory PlatformHealthCheck.fromJson(String key, Map<String, dynamic> json) {
    final Object? details = json['details'];
    return PlatformHealthCheck(
      key: key,
      label: json['label']?.toString() ?? key,
      status: json['status']?.toString() ?? 'degraded',
      message: json['message']?.toString() ?? '',
      details: details is Map<String, dynamic> ? details : const <String, dynamic>{},
    );
  }
}

class PlatformHealthReport {
  const PlatformHealthReport({
    required this.status,
    required this.checkedAt,
    required this.checks,
    required this.warnings,
  });

  final String status;
  final DateTime? checkedAt;
  final List<PlatformHealthCheck> checks;
  final List<PlatformHealthCheck> warnings;

  factory PlatformHealthReport.fromJson(Map<String, dynamic> json) {
    final Object? checks = json['checks'];
    final List<PlatformHealthCheck> parsed = <PlatformHealthCheck>[];
    if (checks is Map<String, dynamic>) {
      checks.forEach((String key, Object? value) {
        if (value is Map<String, dynamic>) {
          parsed.add(PlatformHealthCheck.fromJson(key, value));
        }
      });
    }
    final Object? warnings = json['warnings'];
    final List<PlatformHealthCheck> parsedWarnings = <PlatformHealthCheck>[];
    if (warnings is List<dynamic>) {
      for (final Object? warning in warnings) {
        if (warning is Map<String, dynamic>) {
          parsedWarnings.add(PlatformHealthCheck.fromJson(
            warning['check']?.toString() ?? 'warning',
            warning,
          ));
        }
      }
    }
    return PlatformHealthReport(
      status: json['status']?.toString() ?? 'degraded',
      checkedAt: json['checked_at'] == null
          ? null
          : DateTime.tryParse(json['checked_at'].toString())?.toLocal(),
      checks: parsed,
      warnings: parsedWarnings,
    );
  }
}

class PlatformHealthService {
  PlatformHealthService({ApiClient? apiClient})
      : _apiClient = apiClient ??
            ApiClient(tokenStorage: TokenStorage(key: 'aurexsafe_admin_access_token'));

  final ApiClient _apiClient;

  Future<PlatformHealthReport> fetch() async {
    final Map<String, dynamic> payload = await _apiClient.get('/admin/health');
    final Object? data = payload['data'];
    return PlatformHealthReport.fromJson(
      data is Map<String, dynamic> ? data : <String, dynamic>{},
    );
  }
}
