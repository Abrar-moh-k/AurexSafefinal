import 'package:flutter/foundation.dart';

class AppConstants {
  const AppConstants._();

  // Smart platform-aware API endpoint resolution:
  // 1) Explicit --dart-define=API_BASE_URL=http://192.168.8.192:8000/api (physical Wi-Fi phone)
  // 2) Shortcut --dart-define=LAN_HOST=192.168.8.192
  // 3) Android Emulator (emulator-5554): http://192.168.43.58:8000/api (immune to DHCP / VMware VMnet adapters)
  // 4) Desktop / Chrome / iOS Simulator: http://192.168.43.58:8000/api
  static const String _envApiBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const String _envLanHost = String.fromEnvironment('LAN_HOST');

  static String get apiBaseUrl {
    if (_envApiBaseUrl.isNotEmpty) return _envApiBaseUrl;
    if (_envLanHost.isNotEmpty) return 'http://$_envLanHost:8000/api';
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://192.168.43.58:8000/api';
    }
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

  static const String customerRegisterPath = '/customer/register';
  static const String customerForgotPasswordPath = '/customer/forgot-password';
  static const String customerResetPasswordPath = '/customer/reset-password';
  static const String customerHomePath = '/customer/home';
  static const String customerCategoriesPath = '/customer/categories';
  static const String customerSearchPath = '/customer/search';
  static const String customerProductPath = '/customer/products';
  static const String customerServicePath = '/customer/services';
  static const String customerVendorsPath = '/customer/vendors';
  static const String customerServiceRequestsPath = '/customer/service-requests';
  static const String customerChatOpenPath = '/customer/chat/open';
  static const String customerChatPath = '/customer/chat';
  static const String customerChatbotPath = '/customer/chatbot';
  static const String customerComplaintsPath = '/customer/complaints';
  static const String customerNotificationsPath = '/customer/notifications';
  static const String customerDevicesPath = '/customer/devices';
  static const String customerUploadsPath = '/customer/uploads';
  static const String customerCartPath = '/customer/cart';
  static const String customerApplyCouponPath = '/customer/cart/apply-coupon';
  static const String customerOrdersPath = '/customer/orders';
  static const String customerFavoritesPath = '/customer/favorites';
  static const String customerFavoriteTogglePath = '/customer/favorites/toggle';
  static const String customerFavoriteStatusPath = '/customer/favorites/status';
  static const String customerAddressesPath = '/customer/addresses';
  static const String customerReviewsPath = '/customer/reviews';
  static const String customerReviewEligibilityPath = '/customer/review-eligibility';
  static const String productReviewsPath = '/products';
  static const String serviceReviewsPath = '/services';
  static const String customerPaymentsPath = '/customer/orders';
  static const String customerProfilePath = '/customer/profile';
  static const String customerLoginPath = '/customer/login';
  static const String customerAuthCheckPath = '/customer/auth/check';
  static const String loginPath = '/auth/login';
  static const String vendorTokenStorageKey = 'aurexsafe_vendor_access_token';
  static const String vendorRegisterPath = '/vendor/register';
  static const String vendorLoginPath = '/vendor/login';
  static const String vendorMePath = '/vendor/me';
  static const String vendorLogoutPath = '/vendor/logout';
  static const String vendorForgotPasswordPath = '/vendor/forgot-password';
  static const String vendorVerifyResetCodePath = '/vendor/verify-reset-code';
  static const String vendorResetPasswordPath = '/vendor/reset-password';
  static const String vendorDashboardPath = '/vendor/dashboard';
  static const String vendorProductsPath = '/vendor/products';
  static const String vendorServicesPath = '/vendor/services';
  static const String vendorOrdersPath = '/vendor/orders';
  static const String vendorServiceRequestsPath = '/vendor/service-requests';
  static const String vendorChatbotPath = '/vendor/chatbot';
  static const String vendorChatbotHistoryPath = '/vendor/chatbot/history';
  static const String vendorProfilePath = '/vendor/profile';
  static const String vendorChangePasswordPath = '/vendor/change-password';
  static const String vendorWalletPath = '/vendor/wallet';
  static const String vendorWithdrawalsPath = '/vendor/wallet/withdrawals';
  static const String vendorReportSummaryPath = '/vendor/reports/summary';
  static const String vendorReportsPath = '/vendor/reports';
  static const String vendorChatPath = '/vendor/chat';
  static const String vendorNotificationsPath = '/vendor/notifications';
  static const String adminLoginPath = '/admin/login';
  static const String adminMePath = '/admin/me';
  static const String adminLogoutPath = '/admin/logout';
  static const String adminProfilePath = '/admin/profile';
  static const String adminChangePasswordPath = '/admin/change-password';
  static const String adminDashboardPath = '/admin/dashboard';
  static const String adminCategoriesPath = '/admin/categories';
  static const String adminProductsPath = '/admin/products';
  static const String adminServicesPath = '/admin/services';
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
  static const String registerPath = '/auth/register';
  static const String logoutPath = '/auth/logout';
}

class AppColors {
  const AppColors._();

  // Customer E-Commerce Consumer Identity: Vibrant Orange & Soft Peach
  static const brandBurgundy = 0xFFFF6600;
  static const darkBurgundy = 0xFF1A1D26;
  static const customerRose = 0xFFFF8533;
  static const warmGold = 0xFFFFB36B;

  static const darkBlue = darkBurgundy;
  static const orange = brandBurgundy;

  static const background = 0xFFFAFAFC;
  static const softBackground = 0xFFFAFAFC;
  static const surface = 0xFFFFF4EC;
  static const border = 0xFFECEEF2;
  static const textPrimary = 0xFF181A20;
  static const textSecondary = 0xFF6E7485;
  static const success = 0xFF1E9E6A;
  static const error = 0xFFD93848;
  static const info = 0xFFFF6600;
}
