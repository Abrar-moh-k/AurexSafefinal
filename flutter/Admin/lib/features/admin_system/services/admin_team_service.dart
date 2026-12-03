import '../../../core/network/api_client.dart';
import '../../../core/storage/token_storage.dart';

/// A role that can be assigned to an admin account.
class AdminRoleOption {
  const AdminRoleOption({
    required this.id,
    required this.name,
    required this.slug,
    required this.description,
    required this.permissionsCount,
    required this.locked,
    required this.isDangerous,
  });

  final int id;
  final String name;
  final String slug;
  final String description;
  final int permissionsCount;
  final bool locked;
  final bool isDangerous;

  factory AdminRoleOption.fromJson(Map<String, dynamic> json) {
    return AdminRoleOption(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      permissionsCount: (json['permissions_count'] as num?)?.toInt() ?? 0,
      locked: json['locked'] == true,
      isDangerous: json['is_dangerous'] == true,
    );
  }
}

/// One admin account as returned by `/admin/team`.
class AdminTeamMember {
  const AdminTeamMember({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.status,
    required this.statusReason,
    required this.lastLoginAt,
    required this.createdAt,
    required this.roleSlugs,
    required this.roleNames,
    required this.sessionsCount,
    required this.isSuperAdmin,
  });

  final int id;
  final String name;
  final String email;
  final String? phone;
  final String status;
  final String? statusReason;
  final DateTime? lastLoginAt;
  final DateTime? createdAt;
  final List<String> roleSlugs;
  final List<String> roleNames;
  final int sessionsCount;
  final bool isSuperAdmin;

  String get rolesLabel => roleNames.isEmpty ? 'بدون دور' : roleNames.join(' · ');

  factory AdminTeamMember.fromJson(Map<String, dynamic> json) {
    final List<dynamic> roles =
        json['roles'] is List ? json['roles'] as List<dynamic> : const <dynamic>[];
    final List<Map<String, dynamic>> roleMaps = roles.whereType<Map<String, dynamic>>().toList();
    return AdminTeamMember(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      phone: json['phone']?.toString(),
      status: json['status']?.toString() ?? 'inactive',
      statusReason: json['status_reason']?.toString(),
      lastLoginAt: _date(json['last_login_at']),
      createdAt: _date(json['created_at']),
      roleSlugs: roleMaps.map((Map<String, dynamic> role) => role['slug']?.toString() ?? '').toList(),
      roleNames: roleMaps.map((Map<String, dynamic> role) => role['name']?.toString() ?? '').toList(),
      sessionsCount: (json['sessions_count'] as num?)?.toInt() ?? 0,
      isSuperAdmin: json['is_super_admin'] == true,
    );
  }

  static DateTime? _date(Object? value) =>
      value == null ? null : DateTime.tryParse(value.toString())?.toLocal();
}

/// A Sanctum session (personal access token) of an admin.
class AdminSession {
  const AdminSession({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.lastUsedAt,
  });

  final int id;
  final String name;
  final DateTime? createdAt;
  final DateTime? lastUsedAt;

  factory AdminSession.fromJson(Map<String, dynamic> json) {
    return AdminSession(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? 'جلسة',
      createdAt: AdminTeamMember._date(json['created_at']),
      lastUsedAt: AdminTeamMember._date(json['last_used_at']),
    );
  }
}

class AdminTeamPage {
  const AdminTeamPage({
    required this.items,
    required this.currentPage,
    required this.lastPage,
    required this.total,
    required this.stats,
  });

  final List<AdminTeamMember> items;
  final int currentPage;
  final int lastPage;
  final int total;
  final Map<String, int> stats;
}

/// Admin team management API client.
class AdminTeamService {
  AdminTeamService({ApiClient? apiClient})
      : _apiClient = apiClient ??
            ApiClient(tokenStorage: TokenStorage(key: 'aurexsafe_admin_access_token'));

  final ApiClient _apiClient;

  Future<AdminTeamPage> fetch({
    String? search,
    String? status,
    int page = 1,
    int perPage = 20,
  }) async {
    final Map<String, String> query = <String, String>{
      'page': '$page',
      'per_page': '$perPage',
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      if (status != null && status.isNotEmpty) 'status': status,
    };
    final Map<String, dynamic> payload =
        await _apiClient.get('/admin/team?${Uri(queryParameters: query).query}');
    final Object? data = payload['data'];
    final Object? meta = payload['meta'];
    final Map<String, dynamic> metaMap =
        meta is Map<String, dynamic> ? meta : <String, dynamic>{};
    final Map<String, int> stats = <String, int>{};
    final Object? rawStats = payload['stats'];
    if (rawStats is Map<String, dynamic>) {
      rawStats.forEach((String key, Object? value) {
        if (value is num) stats[key] = value.toInt();
      });
    }
    return AdminTeamPage(
      items: (data is List<dynamic> ? data : const <dynamic>[])
          .whereType<Map<String, dynamic>>()
          .map(AdminTeamMember.fromJson)
          .toList(growable: false),
      currentPage: (metaMap['current_page'] as num?)?.toInt() ?? 1,
      lastPage: (metaMap['last_page'] as num?)?.toInt() ?? 1,
      total: (metaMap['total'] as num?)?.toInt() ?? 0,
      stats: stats,
    );
  }

  /// Assignable roles. Falls back to the role catalogue when the team endpoint
  /// is not exposed to the caller but the roles endpoint is.
  Future<List<AdminRoleOption>> fetchRoles() async {
    final Map<String, dynamic> payload = await _apiClient.get('/admin/team/roles');
    final Object? data = payload['data'];
    if (data is! Map<String, dynamic>) return <AdminRoleOption>[];
    final Object? roles = data['roles'];
    if (roles is! List<dynamic>) return <AdminRoleOption>[];
    return roles
        .whereType<Map<String, dynamic>>()
        .map(AdminRoleOption.fromJson)
        .toList(growable: false);
  }

  /// Returns the member plus, when the backend generated one, a one-time password.
  Future<({AdminTeamMember member, String? temporaryPassword})> create({
    required String name,
    required String email,
    String? phone,
    required List<String> roles,
  }) async {
    final Map<String, dynamic> payload = await _apiClient.post('/admin/team', body: <String, dynamic>{
      'name': name,
      'email': email,
      if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
      'roles': roles,
    });
    final Object? data = payload['data'];
    return (
      member: AdminTeamMember.fromJson(
        data is Map<String, dynamic> ? data : <String, dynamic>{},
      ),
      temporaryPassword: payload['temporary_password']?.toString(),
    );
  }

  Future<AdminTeamMember> updateRoles(int id, List<String> roles) async {
    final Map<String, dynamic> payload = await _apiClient
        .put('/admin/team/$id/roles', body: <String, dynamic>{'roles': roles});
    return AdminTeamMember.fromJson(_asMap(payload['data']));
  }

  Future<AdminTeamMember> updateStatus(int id, {required String status, String? reason}) async {
    final Map<String, dynamic> payload = await _apiClient.put(
      '/admin/team/$id/status',
      body: <String, dynamic>{'status': status, if (reason != null) 'reason': reason},
    );
    return AdminTeamMember.fromJson(_asMap(payload['data']));
  }

  Future<String?> resetPassword(int id) async {
    final Map<String, dynamic> payload = await _apiClient.post('/admin/team/$id/reset-password');
    return payload['temporary_password']?.toString();
  }

  Future<int> revokeSessions(int id, {int? tokenId}) async {
    final Map<String, dynamic> payload = await _apiClient.post(
      '/admin/team/$id/sessions/revoke',
      body: <String, dynamic>{if (tokenId != null) 'token_id': tokenId},
    );
    final Object? data = payload['data'];
    if (data is Map<String, dynamic>) return (data['revoked'] as num?)?.toInt() ?? 0;
    return 0;
  }

  Future<List<AdminSession>> sessions(int id) async {
    final Map<String, dynamic> payload = await _apiClient.get('/admin/team/$id/sessions');
    final Object? data = payload['data'];
    if (data is! List<dynamic>) return <AdminSession>[];
    return data
        .whereType<Map<String, dynamic>>()
        .map(AdminSession.fromJson)
        .toList(growable: false);
  }

  Future<List<AdminSession>> mySessions() async {
    final Map<String, dynamic> payload = await _apiClient.get('/admin/me/sessions');
    final Object? data = payload['data'];
    if (data is! List<dynamic>) return <AdminSession>[];
    return data
        .whereType<Map<String, dynamic>>()
        .map(AdminSession.fromJson)
        .toList(growable: false);
  }

  Map<String, dynamic> _asMap(Object? value) =>
      value is Map<String, dynamic> ? value : <String, dynamic>{};
}
