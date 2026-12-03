import '../../auth/models/auth_user.dart';

class AccountStats {
  const AccountStats({required this.productOrders, required this.serviceRequests, required this.complaints, required this.favorites, required this.unreadNotifications});

  final int productOrders;
  final int serviceRequests;
  final int complaints;
  final int favorites;
  final int unreadNotifications;

  factory AccountStats.fromJson(Map<String, dynamic> json) => AccountStats(
        productOrders: _asInt(json['product_orders']),
        serviceRequests: _asInt(json['service_requests']),
        complaints: _asInt(json['complaints']),
        favorites: _asInt(json['favorites']),
        unreadNotifications: _asInt(json['unread_notifications']),
      );
}

class UserSettingsModel {
  const UserSettingsModel({
    required this.id,
    required this.language,
    required this.theme,
    required this.notificationOrders,
    required this.notificationServices,
    required this.notificationOffers,
    required this.notificationChat,
    this.fontSize = 'default',
    this.notificationMarketing = false,
    this.notificationsEnabled = true,
  });

  final int id;
  final String language;
  final String theme;
  final bool notificationOrders;
  final bool notificationServices;
  final bool notificationOffers;
  final bool notificationChat;
  final String fontSize;
  final bool notificationMarketing;
  final bool notificationsEnabled;

  bool get isDark => theme == 'dark';

  UserSettingsModel copyWith({
    String? language,
    String? theme,
    bool? notificationOrders,
    bool? notificationServices,
    bool? notificationOffers,
    bool? notificationChat,
    String? fontSize,
    bool? notificationMarketing,
    bool? notificationsEnabled,
  }) =>
      UserSettingsModel(
        id: id,
        language: language ?? this.language,
        theme: theme ?? this.theme,
        notificationOrders: notificationOrders ?? this.notificationOrders,
        notificationServices: notificationServices ?? this.notificationServices,
        notificationOffers: notificationOffers ?? this.notificationOffers,
        notificationChat: notificationChat ?? this.notificationChat,
        fontSize: fontSize ?? this.fontSize,
        notificationMarketing: notificationMarketing ?? this.notificationMarketing,
        notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      );

  factory UserSettingsModel.fromJson(Map<String, dynamic> json) => UserSettingsModel(id: _asInt(json['id']), language: json['language']?.toString() ?? 'ar', theme: json['theme']?.toString() ?? 'light', notificationOrders: json['notification_orders'] != false, notificationServices: json['notification_services'] != false, notificationOffers: json['notification_offers'] != false, notificationChat: json['notification_chat'] == true, fontSize: json['font_size']?.toString() ?? 'default', notificationMarketing: json['notification_marketing'] == true, notificationsEnabled: json['notifications_enabled'] != false);
}

class CustomerProfileModel {
  const CustomerProfileModel({required this.user, required this.stats, required this.settings});

  final AuthUser user;
  final AccountStats stats;
  final UserSettingsModel settings;

  factory CustomerProfileModel.fromJson(Map<String, dynamic> json) {
    return CustomerProfileModel(
      user: AuthUser.fromJson(Map<String, dynamic>.from(json['user'] as Map)),
      stats: AccountStats.fromJson(json['stats'] is Map ? Map<String, dynamic>.from(json['stats'] as Map) : const {}),
      settings: UserSettingsModel.fromJson(json['settings'] is Map ? Map<String, dynamic>.from(json['settings'] as Map) : const {}),
    );
  }
}

int _asInt(dynamic value) {
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

/// One signed-in device. Derived from `personal_access_tokens`: the raw bearer
/// token is never exposed, only its metadata and whether it is this device.
class AccountSessionModel {
  const AccountSessionModel({
    required this.id,
    required this.deviceName,
    required this.isCurrent,
    this.platform,
    this.createdAt,
    this.lastUsedAt,
  });

  final int id;
  final String deviceName;
  final bool isCurrent;
  final String? platform;
  final DateTime? createdAt;
  final DateTime? lastUsedAt;

  String get platformLabel => switch (platform) {
        'android' => 'Android',
        'ios' => 'iOS',
        'web' => 'Web',
        _ => 'جهاز غير معروف',
      };

  factory AccountSessionModel.fromJson(Map<String, dynamic> json) => AccountSessionModel(
        id: (json['id'] as num?)?.toInt() ?? 0,
        deviceName: json['device_name']?.toString() ?? 'جهاز',
        isCurrent: json['is_current'] == true,
        platform: json['platform']?.toString(),
        createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
        lastUsedAt: DateTime.tryParse(json['last_used_at']?.toString() ?? ''),
      );
}
