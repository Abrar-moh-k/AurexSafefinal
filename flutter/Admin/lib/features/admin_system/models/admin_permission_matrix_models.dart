/// Models for the permission matrix (`GET /admin/permissions/matrix`).
///
/// The backend returns modules → permissions and roles → granted permission ids;
/// the UI must not compute or assume any grant locally, otherwise a failed save
/// would silently look applied.
class AdminMatrixPermission {
  const AdminMatrixPermission({required this.id, required this.slug, required this.name});

  final int id;
  final String slug;
  final String name;

  factory AdminMatrixPermission.fromJson(Map<String, dynamic> json) => AdminMatrixPermission(
        id: (json['id'] as num?)?.toInt() ?? 0,
        slug: json['slug']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
      );
}

class AdminMatrixModule {
  const AdminMatrixModule({required this.module, required this.permissions});

  final String module;
  final List<AdminMatrixPermission> permissions;

  String get label => switch (module) {
        'dashboard' => 'لوحة القيادة',
        'users' => 'المستخدمون',
        'vendors' => 'التجار',
        'catalog' => 'الكتالوج',
        'products' => 'المنتجات',
        'services' => 'الخدمات',
        'orders' => 'الطلبات',
        'service_requests' => 'طلبات الخدمات',
        'delivery' => 'التوصيل',
        'payments' => 'المدفوعات',
        'finance' => 'المالية',
        'commissions' => 'العمولات',
        'wallets' => 'المحافظ',
        'complaints' => 'الشكاوى',
        'disputes' => 'النزاعات',
        'marketing' => 'التسويق',
        'reports' => 'التقارير',
        'notifications' => 'الإشعارات',
        'settings' => 'الإعدادات',
        'roles' => 'الأدوار والصلاحيات',
        'audit' => 'سجل التدقيق',
        _ => module,
      };

  factory AdminMatrixModule.fromJson(Map<String, dynamic> json) => AdminMatrixModule(
        module: json['module']?.toString() ?? '',
        permissions: json['permissions'] is List
            ? (json['permissions'] as List)
                .whereType<Map>()
                .map((item) => AdminMatrixPermission.fromJson(Map<String, dynamic>.from(item)))
                .toList()
            : const <AdminMatrixPermission>[],
      );
}

class AdminMatrixRole {
  const AdminMatrixRole({
    required this.id,
    required this.name,
    required this.slug,
    required this.locked,
    required this.permissionIds,
  });

  final int id;
  final String name;
  final String slug;

  /// Super Admin: the backend refuses edits, so the grid must render it read-only.
  final bool locked;
  final Set<int> permissionIds;

  AdminMatrixRole copyWith({Set<int>? permissionIds}) => AdminMatrixRole(
        id: id,
        name: name,
        slug: slug,
        locked: locked,
        permissionIds: permissionIds ?? this.permissionIds,
      );

  factory AdminMatrixRole.fromJson(Map<String, dynamic> json) => AdminMatrixRole(
        id: (json['id'] as num?)?.toInt() ?? 0,
        name: json['name']?.toString() ?? '',
        slug: json['slug']?.toString() ?? '',
        locked: json['locked'] == true,
        permissionIds: json['permission_ids'] is List
            ? (json['permission_ids'] as List).whereType<num>().map((id) => id.toInt()).toSet()
            : <int>{},
      );
}

class AdminPermissionMatrix {
  const AdminPermissionMatrix({
    required this.modules,
    required this.roles,
    required this.sensitiveModules,
  });

  final List<AdminMatrixModule> modules;
  final List<AdminMatrixRole> roles;
  final Set<String> sensitiveModules;

  factory AdminPermissionMatrix.fromJson(Map<String, dynamic> json) => AdminPermissionMatrix(
        modules: json['modules'] is List
            ? (json['modules'] as List)
                .whereType<Map>()
                .map((item) => AdminMatrixModule.fromJson(Map<String, dynamic>.from(item)))
                .toList()
            : const <AdminMatrixModule>[],
        roles: json['roles'] is List
            ? (json['roles'] as List)
                .whereType<Map>()
                .map((item) => AdminMatrixRole.fromJson(Map<String, dynamic>.from(item)))
                .toList()
            : const <AdminMatrixRole>[],
        sensitiveModules: json['sensitive_modules'] is List
            ? (json['sensitive_modules'] as List).map((item) => item.toString()).toSet()
            : const <String>{},
      );
}
