import '../../../core/network/api_client.dart';
import '../../../core/storage/token_storage.dart';

/// One row of global search results.
class AdminSearchResult {
  const AdminSearchResult({
    required this.id,
    required this.title,
    required this.reference,
    required this.subtitle,
    required this.status,
    required this.screen,
  });

  final int id;
  final String title;
  final String reference;
  final String subtitle;
  final String status;

  /// Navigation id from [AdminNavRegistry] (e.g. `orders`), resolved by the shell.
  final String screen;

  factory AdminSearchResult.fromJson(Map<String, dynamic> json) {
    return AdminSearchResult(
      id: (json['id'] as num?)?.toInt() ?? 0,
      title: json['title']?.toString() ?? '',
      reference: json['reference']?.toString() ?? '',
      subtitle: json['subtitle']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      screen: json['screen']?.toString() ?? '',
    );
  }
}

/// A group of results of one entity type.
class AdminSearchGroup {
  const AdminSearchGroup({required this.key, required this.label, required this.items});

  final String key;
  final String label;
  final List<AdminSearchResult> items;

  factory AdminSearchGroup.fromJson(Map<String, dynamic> json) {
    final List<dynamic> rawItems = json['items'] is List ? json['items'] as List<dynamic> : const <dynamic>[];
    return AdminSearchGroup(
      key: json['key']?.toString() ?? '',
      label: json['label']?.toString() ?? '',
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(AdminSearchResult.fromJson)
          .toList(growable: false),
    );
  }
}

/// Sidebar badge counters and global search, both permission-scoped server side.
class AdminWorkspaceService {
  AdminWorkspaceService({ApiClient? apiClient})
      : _apiClient = apiClient ??
            ApiClient(tokenStorage: TokenStorage(key: 'aurexsafe_admin_access_token'));

  final ApiClient _apiClient;

  /// Returns only the counters the current admin is allowed to act on. A
  /// failure is non-fatal: the shell simply renders without badges.
  Future<Map<String, int>> fetchBadges() async {
    final Map<String, dynamic> payload = await _apiClient.get('/admin/workspace/badges');
    final Object? data = payload['data'];
    if (data is! Map<String, dynamic>) return <String, int>{};
    final Object? badges = data['badges'];
    if (badges is! Map<String, dynamic>) return <String, int>{};
    final Map<String, int> parsed = <String, int>{};
    badges.forEach((String key, Object? value) {
      if (value is num) parsed[key] = value.toInt();
    });
    return parsed;
  }

  Future<List<AdminSearchGroup>> search(String query, {int limit = 5}) async {
    final String trimmed = query.trim();
    if (trimmed.length < 2) return <AdminSearchGroup>[];
    final Map<String, dynamic> payload = await _apiClient
        .get('/admin/search?q=${Uri.encodeQueryComponent(trimmed)}&limit=$limit');
    final Object? data = payload['data'];
    if (data is! List<dynamic>) return <AdminSearchGroup>[];
    return data
        .whereType<Map<String, dynamic>>()
        .map(AdminSearchGroup.fromJson)
        .where((AdminSearchGroup group) => group.items.isNotEmpty)
        .toList(growable: false);
  }
}
