import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/token_storage.dart';
import '../models/admin_permission_matrix_models.dart';

/// Client for the permission matrix.
///
/// Saving is per-cell (`PUT /admin/roles/{role}/permissions/{permission}`) so two
/// Super Admins editing different modules never overwrite each other's change —
/// the whole-list endpoint remains available for "save all" flows.
class AdminPermissionMatrixService {
  AdminPermissionMatrixService({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient(tokenStorage: TokenStorage(key: 'aurexsafe_admin_access_token'));

  final ApiClient _apiClient;

  static const String _matrixPath = '/admin/permissions/matrix';

  Future<AdminPermissionMatrix> fetch() async {
    final payload = await _apiClient.get(_matrixPath);
    final data = payload['data'];
    return AdminPermissionMatrix.fromJson(data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{});
  }

  /// Grants or revokes a single permission. Returns the role as the server now
  /// sees it, so callers can reconcile instead of assuming the click applied.
  Future<AdminMatrixRole> setPermission({
    required int roleId,
    required int permissionId,
    required bool granted,
  }) async {
    final payload = await _apiClient.put(
      '${AppConstants.adminRolesPath}/$roleId/permissions/$permissionId',
      body: {'granted': granted},
    );
    final data = payload['data'];
    final role = data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
    final permissions = role['permissions'];
    return AdminMatrixRole(
      id: (role['id'] as num?)?.toInt() ?? roleId,
      name: role['name']?.toString() ?? '',
      slug: role['slug']?.toString() ?? '',
      locked: role['locked'] == true,
      permissionIds: permissions is List
          ? permissions
              .whereType<Map>()
              .map((item) => (item['id'] as num?)?.toInt() ?? 0)
              .where((id) => id != 0)
              .toSet()
          : <int>{},
    );
  }
}
