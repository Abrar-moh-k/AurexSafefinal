class AdminSystemPagination {
  const AdminSystemPagination({required this.currentPage, required this.lastPage, required this.perPage, required this.total});
  final int currentPage, lastPage, perPage, total;
  factory AdminSystemPagination.fromJson(dynamic value) { final json = _mapSystem(value); return AdminSystemPagination(currentPage: _intSystem(json['current_page'], 1), lastPage: _intSystem(json['last_page'], 1), perPage: _intSystem(json['per_page'], 20), total: _intSystem(json['total'])); }
}

class AdminNotificationItem {
  const AdminNotificationItem({required this.id, required this.title, required this.body, required this.type, required this.isRead, required this.createdAt, required this.referenceType, required this.referenceId});
  final int id;
  final String title, body, type, referenceType;
  final bool isRead;
  final int? referenceId;
  final DateTime? createdAt;
  factory AdminNotificationItem.fromJson(Map<String, dynamic> json) => AdminNotificationItem(id: _intSystem(json['id']), title: _strSystem(json['title']), body: _strSystem(json['body']), type: _strSystem(json['type']), isRead: json['is_read'] == true, createdAt: _dateSystem(json['created_at']), referenceType: _strSystem(json['reference_type']), referenceId: json['reference_id'] == null ? null : _intSystem(json['reference_id']));
}

class AdminNotificationsPage {
  const AdminNotificationsPage({required this.items, required this.meta, required this.total, required this.unread});
  final List<AdminNotificationItem> items;
  final AdminSystemPagination meta;
  final int total, unread;
  factory AdminNotificationsPage.fromJson(Map<String, dynamic> json) { final stats = _mapSystem(json['stats']); return AdminNotificationsPage(items: _listSystem(json['data'], AdminNotificationItem.fromJson), meta: AdminSystemPagination.fromJson(json['meta']), total: _intSystem(stats['total']), unread: _intSystem(stats['unread'])); }
}

class AdminReportData {
  const AdminReportData({required this.period, required this.summary, required this.ordersByStatus, required this.servicesByStatus, required this.topVendors, required this.topProducts, required this.complaints});
  final String period;
  final Map<String, dynamic> summary, complaints;
  final List<Map<String, dynamic>> ordersByStatus, servicesByStatus, topVendors, topProducts;
  factory AdminReportData.fromJson(Map<String, dynamic> json) => AdminReportData(period: _strSystem(json['period'], 'month'), summary: _mapSystem(json['summary']), ordersByStatus: _mapListSystem(json['orders_by_status']), servicesByStatus: _mapListSystem(json['services_by_status']), topVendors: _mapListSystem(json['top_vendors']), topProducts: _mapListSystem(json['top_products']), complaints: _mapSystem(json['complaints']));
}

class AdminSystemSetting {
  const AdminSystemSetting({required this.id, required this.key, required this.label, required this.group, required this.type, required this.value});
  final int id;
  final String key, label, group, type;
  final dynamic value;
  factory AdminSystemSetting.fromJson(Map<String, dynamic> json) => AdminSystemSetting(id: _intSystem(json['id']), key: _strSystem(json['key']), label: _strSystem(json['label']), group: _strSystem(json['group']), type: _strSystem(json['type']), value: json['value']);
}

class AdminSettingsData {
  const AdminSettingsData({required this.settings});
  final List<AdminSystemSetting> settings;
  factory AdminSettingsData.fromJson(Map<String, dynamic> json) => AdminSettingsData(settings: _listSystem(json['settings'], AdminSystemSetting.fromJson));
}

class AdminPermissionItem {
  const AdminPermissionItem({required this.id, required this.name, required this.slug, required this.module, required this.description});
  final int id;
  final String name, slug, module, description;
  factory AdminPermissionItem.fromJson(Map<String, dynamic> json) => AdminPermissionItem(id: _intSystem(json['id']), name: _strSystem(json['name']), slug: _strSystem(json['slug']), module: _strSystem(json['module']), description: _strSystem(json['description']));
}

class AdminRoleItem {
  const AdminRoleItem({required this.id, required this.name, required this.slug, required this.description, required this.status, required this.usersCount, required this.locked, required this.permissions});
  final int id, usersCount;
  final String name, slug, description, status;
  final bool locked;
  final List<AdminPermissionItem> permissions;
  factory AdminRoleItem.fromJson(Map<String, dynamic> json) => AdminRoleItem(id: _intSystem(json['id']), name: _strSystem(json['name']), slug: _strSystem(json['slug']), description: _strSystem(json['description']), status: _strSystem(json['status']), usersCount: _intSystem(json['users_count']), locked: json['locked'] == true, permissions: _listSystem(json['permissions'], AdminPermissionItem.fromJson));
}

class AdminRolesData {
  const AdminRolesData({required this.roles, required this.permissions});
  final List<AdminRoleItem> roles;
  final List<AdminPermissionItem> permissions;
  factory AdminRolesData.fromJson(Map<String, dynamic> json) => AdminRolesData(roles: _listSystem(json['roles'], AdminRoleItem.fromJson), permissions: _listSystem(json['permissions'], AdminPermissionItem.fromJson));
}

String _strSystem(dynamic value, [String fallback = '']) => value == null || value.toString().isEmpty ? fallback : value.toString();
int _intSystem(dynamic value, [int fallback = 0]) => value is num ? value.toInt() : int.tryParse(value?.toString() ?? '') ?? fallback;
DateTime? _dateSystem(dynamic value) => value == null ? null : DateTime.tryParse(value.toString());
Map<String, dynamic> _mapSystem(dynamic value) => value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};
List<T> _listSystem<T>(dynamic value, T Function(Map<String, dynamic>) parser) => value is List ? value.whereType<Map>().map((item) => parser(Map<String, dynamic>.from(item))).toList() : <T>[];
List<Map<String, dynamic>> _mapListSystem(dynamic value) => value is List ? value.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList() : <Map<String, dynamic>>[];
