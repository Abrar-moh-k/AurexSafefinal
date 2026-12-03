import 'package:flutter/foundation.dart';

class AppConstants {
  const AppConstants._();

  static const String _envApiBaseUrl = String.fromEnvironment('API_BASE_URL');

  static const String _envLanHost = String.fromEnvironment('LAN_HOST');

  static String get apiBaseUrl {
    // 1. رابط API الممرر عند التشغيل
    if (_envApiBaseUrl.isNotEmpty) {
      return _envApiBaseUrl;
    }

    // 2. عنوان LAN الممرر عند التشغيل
    if (_envLanHost.isNotEmpty) {
      return 'http://$_envLanHost:8000/api';
    }

    // 3. Flutter Web Server / Chrome
    if (kIsWeb) {
      return 'http://172.0.0.1:8000/api';
    }

    // 4. Android Emulator
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://192.168.43.58:8000/api';
    }

    // 5. باقي المنصات
    return 'http://192.168.43.58:8000/api';
  }

  static String validateApiBaseUrl(String value) {
    final uri = Uri.tryParse(value);
    if (kReleaseMode && (uri == null || uri.scheme != 'https')) {
      throw StateError('Release builds require an HTTPS API_BASE_URL.');
    }
    return value;
  }

  static const String appName = 'AurexSafe';
  static const String appTagline = 'Your Trusted Safety Marketplace';
  static const String logoAsset = 'assets/branding/aurexsafe_logo.png';

  static const Duration splashMinimumDuration = Duration(milliseconds: 1200);
  static const Duration apiTimeout = Duration(seconds: 30);

  static const String vendorTokenStorageKey = 'aurexsafe_vendor_access_token';
  static const String adminLoginPath = '/admin/login';
  static const String adminMePath = '/admin/me';
  static const String adminLogoutPath = '/admin/logout';
  static const String adminProfilePath = '/admin/profile';
  static const String adminChangePasswordPath = '/admin/change-password';
  static const String adminDashboardPath = '/admin/dashboard';
  static const String adminDeliveriesPath = '/admin/deliveries';
  static const String adminDeliveryDriversPath = '/admin/delivery-drivers';
  static const String adminOrdersPath = '/admin/orders';
  static const String adminServiceRequestsPath = '/admin/service-requests';
  static const String adminComplaintsPath = '/admin/complaints';
  static const String adminChatPath = '/admin/chat';
  static const String adminNotificationsPath = '/admin/notifications';
  static const String adminReportsPath = '/admin/reports';
  static const String adminSettingsPath = '/admin/settings';
  static const String adminRolesPath = '/admin/roles';
  static const String adminPaymentsPath = '/admin/payments';
  static const String adminCommissionRulesPath = '/admin/commission-rules';
  static const String adminCommissionEntriesPath = '/admin/commission-entries';
  static const String adminWalletsPath = '/admin/wallets';
  static const String adminDisputesPath = '/admin/disputes';
  static const String adminCouponsPath = '/admin/coupons';
  static const String adminBannersPath = '/admin/banners';
  static const String adminActivityLogsPath = '/admin/activity-logs';
  static const String adminWorkspaceBadgesPath = '/admin/workspace/badges';
  static const String adminWorkspaceNavigationPath = '/admin/workspace/navigation';
  static const String adminSearchPath = '/admin/search';
  static const String adminHealthPath = '/admin/health';
  static const String adminTeamPath = '/admin/team';
  static const String adminTeamRolesPath = '/admin/team/roles';
  static const String adminMySessionsPath = '/admin/me/sessions';
  static const String adminRefundRequestsPath = '/admin/refund-requests';
  static const String adminWithdrawalRequestsPath = '/admin/withdrawal-requests';
  static const String adminFinanceWorkflowPolicyPath = '/admin/finance-workflow/policy';
}

class AppColors {
  const AppColors._();

  // AurexSafe Admin Identity: Enterprise Control Center & Governance
  static const brandBurgundy = 0xFF3259E8; // Royal Blue
  static const darkBurgundy = 0xFF1C1E26; // Deep Charcoal
  static const vendorWine = 0xFF2647C4; // Deep Royal Blue
  static const warmGold = 0xFF5B7CFA; // Accent Indigo

  static const background = 0xFFF5F6FA; // Slate Grey
  static const softBackground = 0xFFF5F6FA;
  static const surface = 0xFFDCE5FF; // Periwinkle Tint
  static const border = 0xFFE1E5F0;
  static const textPrimary = 0xFF1C1E26;
  static const textSecondary = 0xFF646B82;
  static const success = 0xFF1E9E6A;
  static const error = 0xFFD93848;
  static const info = brandBurgundy;

  // Backward-compatible names used by existing Admin screens.
  static const darkBlue = darkBurgundy;
  static const orange = brandBurgundy;
}
