class AuthUser {
  const AuthUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.status,
    this.phone,
    this.profileImage,
    this.emailVerifiedAt,
    this.phoneVerifiedAt,
    this.address = const {},
    this.permissions = const <String>[],
  });

  final int id;
  final String name;
  final String email;
  final String role;
  final String status;
  final String? phone;
  final String? profileImage;
  final DateTime? emailVerifiedAt;
  final DateTime? phoneVerifiedAt;

  bool get isEmailVerified => emailVerifiedAt != null;
  bool get isPhoneVerified => phoneVerifiedAt != null;
  final Map<String, dynamic> address;
  final List<String> permissions;

  bool hasPermission(String permission) => role == 'admin' && (permissions.contains(permission) || permissions.contains('*'));

  bool get isActive => status == 'active';
  bool get isCustomer => role == 'customer';

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    return AuthUser(
      id: (json['id'] as num).toInt(),
      name: json['name']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      role: json['role']?.toString() ?? 'customer',
      status: json['status']?.toString() ?? 'inactive',
      phone: json['phone']?.toString(),
      profileImage: json['profile_image']?.toString(),
      emailVerifiedAt: json['email_verified_at'] == null
          ? null
          : DateTime.tryParse(json['email_verified_at'].toString()),
      phoneVerifiedAt: json['phone_verified_at'] == null
          ? null
          : DateTime.tryParse(json['phone_verified_at'].toString()),
      address: json['address'] is Map
          ? Map<String, dynamic>.from(json['address'] as Map)
          : const {},
      permissions: json['permissions'] is List ? List<String>.from((json['permissions'] as List).map((value) => value.toString())) : const <String>[],
    );
  }

  AuthUser copyWith({
    String? name,
    String? email,
    String? phone,
    String? profileImage,
    Map<String, dynamic>? address,
    DateTime? emailVerifiedAt,
    DateTime? phoneVerifiedAt,
  }) =>
      AuthUser(
        id: id,
        name: name ?? this.name,
        email: email ?? this.email,
        role: role,
        status: status,
        phone: phone ?? this.phone,
        profileImage: profileImage ?? this.profileImage,
        emailVerifiedAt: emailVerifiedAt ?? this.emailVerifiedAt,
        phoneVerifiedAt: phoneVerifiedAt ?? this.phoneVerifiedAt,
        address: address ?? this.address,
        permissions: permissions,
      );
}
