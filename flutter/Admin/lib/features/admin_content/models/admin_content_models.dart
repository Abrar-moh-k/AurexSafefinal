class AdminContentPagination {
  const AdminContentPagination({required this.currentPage, required this.lastPage, required this.total});
  final int currentPage, lastPage, total;
  factory AdminContentPagination.fromJson(dynamic value) {
    final map = _contentMap(value);
    return AdminContentPagination(
        currentPage: _contentInt(map['current_page'], 1),
        lastPage: _contentInt(map['last_page'], 1),
        total: _contentInt(map['total']));
  }
}

class AdminCouponItem {
  const AdminCouponItem(
      {required this.id,
      required this.code,
      required this.discountType,
      required this.discountValue,
      required this.minimumOrderAmount,
      required this.usageLimit,
      required this.usedCount,
      required this.status,
      required this.startsAt,
      required this.endsAt});
  final int id, usageLimit, usedCount;
  final String code, discountType, status;
  final double discountValue, minimumOrderAmount;
  final DateTime? startsAt, endsAt;
  factory AdminCouponItem.fromJson(Map<String, dynamic> json) => AdminCouponItem(
      id: _contentInt(json['id']),
      code: _contentString(json['code']),
      discountType: _contentString(json['discount_type']),
      discountValue: _contentDouble(json['discount_value']),
      minimumOrderAmount: _contentDouble(json['minimum_order_amount']),
      usageLimit: _contentInt(json['usage_limit']),
      usedCount: _contentInt(json['used_count']),
      status: _contentString(json['status']),
      startsAt: _contentDate(json['starts_at']),
      endsAt: _contentDate(json['ends_at']));
}

class AdminBannerItem {
  const AdminBannerItem(
      {required this.id,
      required this.title,
      required this.description,
      required this.imageUrl,
      required this.targetType,
      required this.targetValue,
      required this.sortOrder,
      required this.status,
      required this.startsAt,
      required this.endsAt});
  final int id, sortOrder;
  final String title, description, imageUrl, targetType, targetValue, status;
  final DateTime? startsAt, endsAt;
  factory AdminBannerItem.fromJson(Map<String, dynamic> json) => AdminBannerItem(
      id: _contentInt(json['id']),
      title: _contentString(json['title']),
      description: _contentString(json['description']),
      imageUrl: _contentString(json['image_url']),
      targetType: _contentString(json['target_type']),
      targetValue: _contentString(json['target_value']),
      sortOrder: _contentInt(json['sort_order']),
      status: _contentString(json['status']),
      startsAt: _contentDate(json['starts_at']),
      endsAt: _contentDate(json['ends_at']));
}

class AdminAuditItem {
  const AdminAuditItem(
      {required this.id,
      required this.action,
      required this.description,
      required this.userName,
      required this.userEmail,
      required this.subjectType,
      required this.subjectId,
      required this.ipAddress,
      required this.createdAt});
  final int id;
  final String action, description, userName, userEmail, subjectType, ipAddress;
  final int? subjectId;
  final DateTime? createdAt;
  factory AdminAuditItem.fromJson(Map<String, dynamic> json) {
    final user = _contentMap(json['user']);
    return AdminAuditItem(
        id: _contentInt(json['id']),
        action: _contentString(json['action']),
        description: _contentString(json['description']),
        userName: _contentString(user['name'], 'النظام'),
        userEmail: _contentString(user['email']),
        subjectType: _contentString(json['subject_type']),
        subjectId: json['subject_id'] == null ? null : _contentInt(json['subject_id']),
        ipAddress: _contentString(json['ip_address']),
        createdAt: _contentDate(json['created_at']));
  }
}

Map<String, dynamic> _contentMap(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};
String _contentString(dynamic value, [String fallback = '']) =>
    value == null || value.toString().isEmpty ? fallback : value.toString();
int _contentInt(dynamic value, [int fallback = 0]) =>
    value is num ? value.toInt() : int.tryParse(value?.toString() ?? '') ?? fallback;
double _contentDouble(dynamic value) => value is num ? value.toDouble() : double.tryParse(value?.toString() ?? '') ?? 0;
DateTime? _contentDate(dynamic value) => value == null ? null : DateTime.tryParse(value.toString());
