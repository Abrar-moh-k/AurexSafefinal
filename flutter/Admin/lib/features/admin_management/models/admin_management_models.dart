class AdminPagination {
  const AdminPagination({required this.currentPage, required this.lastPage, required this.perPage, required this.total});
  final int currentPage, lastPage, perPage, total;
  factory AdminPagination.fromJson(dynamic value) {
    final json = value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};
    return AdminPagination(
      currentPage: _int(json['current_page'], 1),
      lastPage: _int(json['last_page'], 1),
      perPage: _int(json['per_page'], 15),
      total: _int(json['total']),
    );
  }
}

class AdminUserModel {
  const AdminUserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.role,
    required this.status,
    required this.statusReason,
    required this.profileImage,
    required this.createdAt,
    required this.lastLoginAt,
    this.vendor,
  });
  final int id;
  final String name, email, phone, role, status, statusReason, profileImage;
  final DateTime? createdAt, lastLoginAt;
  final AdminUserVendorSummary? vendor;
  factory AdminUserModel.fromJson(Map<String, dynamic> json) => AdminUserModel(
        id: _int(json['id']),
        name: _string(json['name']),
        email: _string(json['email']),
        phone: _string(json['phone']),
        role: _string(json['role']),
        status: _string(json['status']),
        statusReason: _string(json['status_reason']),
        profileImage: _string(json['profile_image']),
        createdAt: _date(json['created_at']),
        lastLoginAt: _date(json['last_login_at']),
        vendor: json['vendor'] is Map ? AdminUserVendorSummary.fromJson(Map<String, dynamic>.from(json['vendor'] as Map)) : null,
      );
}

class AdminUserVendorSummary {
  const AdminUserVendorSummary({required this.id, required this.storeName, required this.status});
  final int id;
  final String storeName, status;
  factory AdminUserVendorSummary.fromJson(Map<String, dynamic> json) => AdminUserVendorSummary(
        id: _int(json['id']),
        storeName: _string(json['store_name']),
        status: _string(json['status']),
      );
}

class AdminUserStats {
  const AdminUserStats({required this.total, required this.customers, required this.vendors, required this.active, required this.suspended});
  final int total, customers, vendors, active, suspended;
  factory AdminUserStats.fromJson(Map<String, dynamic> json) => AdminUserStats(
        total: _int(json['total']),
        customers: _int(json['customers']),
        vendors: _int(json['vendors']),
        active: _int(json['active']),
        suspended: _int(json['suspended']),
      );
}

class AdminVendorModel {
  const AdminVendorModel({
    required this.id,
    required this.userId,
    required this.storeName,
    required this.legalBusinessName,
    required this.businessType,
    required this.commercialRegistrationNumber,
    required this.taxNumber,
    required this.city,
    required this.logoUrl,
    required this.status,
    required this.onboardingStatus,
    required this.completionPercentage,
    required this.statusReason,
    required this.additionalInfoNotes,
    required this.vendorStatus,
    required this.userStatus,
    required this.createdAt,
    required this.approvedAt,
    required this.suspendedAt,
    required this.user,
    required this.products,
    required this.services,
    this.representative = const <String, dynamic>{},
    this.documents = const <Map<String, dynamic>>[],
    this.bankAccounts = const <Map<String, dynamic>>[],
    this.reviews = const <Map<String, dynamic>>[],
  });

  final int id, userId, products, services, completionPercentage;
  final String storeName,
      legalBusinessName,
      businessType,
      commercialRegistrationNumber,
      taxNumber,
      city,
      logoUrl,
      status,
      onboardingStatus,
      statusReason,
      additionalInfoNotes,
      vendorStatus,
      userStatus;
  final DateTime? createdAt, approvedAt, suspendedAt;
  final AdminVendorAccount? user;
  final Map<String, dynamic> representative;
  final List<Map<String, dynamic>> documents;
  final List<Map<String, dynamic>> bankAccounts;
  final List<Map<String, dynamic>> reviews;

  factory AdminVendorModel.fromJson(Map<String, dynamic> json) {
    final metrics = json['metrics'] is Map ? Map<String, dynamic>.from(json['metrics'] as Map) : <String, dynamic>{};
    return AdminVendorModel(
      id: _int(json['id']),
      userId: _int(json['user_id']),
      storeName: _string(json['store_name']),
      legalBusinessName: _string(json['legal_business_name']),
      businessType: _string(json['business_type'], 'company'),
      commercialRegistrationNumber: _string(json['commercial_registration_number']),
      taxNumber: _string(json['tax_number']),
      city: _string(json['city']),
      logoUrl: _string(json['logo_url']),
      status: _string(json['status']),
      onboardingStatus: _string(json['onboarding_status'], _string(json['status'])),
      completionPercentage: _int(json['completion_percentage'], 0),
      statusReason: _string(json['status_reason']),
      additionalInfoNotes: _string(json['additional_info_notes']),
      vendorStatus: _string(json['vendor_status']),
      userStatus: _string(json['user_status']),
      createdAt: _date(json['created_at']),
      approvedAt: _date(json['approved_at']),
      suspendedAt: _date(json['suspended_at']),
      user: json['user'] is Map ? AdminVendorAccount.fromJson(Map<String, dynamic>.from(json['user'] as Map)) : null,
      products: _int(metrics['products']),
      services: _int(metrics['services']),
      representative: json['representative'] is Map
          ? Map<String, dynamic>.from(json['representative'] as Map)
          : <String, dynamic>{},
      documents: json['documents'] is List
          ? (json['documents'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : <Map<String, dynamic>>[],
      bankAccounts: json['bank_accounts'] is List
          ? (json['bank_accounts'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : <Map<String, dynamic>>[],
      reviews: json['reviews'] is List
          ? (json['reviews'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : <Map<String, dynamic>>[],
    );
  }
}

class AdminVendorAccount {
  const AdminVendorAccount({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.status,
    required this.lastLoginAt,
  });
  final int id;
  final String name, email, phone, status;
  final DateTime? lastLoginAt;
  factory AdminVendorAccount.fromJson(Map<String, dynamic> json) => AdminVendorAccount(
        id: _int(json['id']),
        name: _string(json['name']),
        email: _string(json['email']),
        phone: _string(json['phone']),
        status: _string(json['status']),
        lastLoginAt: _date(json['last_login_at']),
      );
}

class AdminVendorStats {
  const AdminVendorStats({
    required this.total,
    required this.pending,
    required this.active,
    required this.rejected,
    required this.suspended,
  });
  final int total, pending, active, rejected, suspended;
  factory AdminVendorStats.fromJson(Map<String, dynamic> json) => AdminVendorStats(
        total: _int(json['total']),
        pending: _int(json['pending']),
        active: _int(json['active']),
        rejected: _int(json['rejected']),
        suspended: _int(json['suspended']),
      );
}

String _string(dynamic value, [String fallback = '']) =>
    value?.toString().isNotEmpty == true ? value.toString() : fallback;
int _int(dynamic value, [int fallback = 0]) =>
    value is num ? value.toInt() : int.tryParse(value?.toString() ?? '') ?? fallback;
DateTime? _date(dynamic value) => value == null ? null : DateTime.tryParse(value.toString());
