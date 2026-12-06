import 'package:flutter/foundation.dart';

class AppConstants {
  const AppConstants._();

  static const String _envApiBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const String _envLanHost = String.fromEnvironment('LAN_HOST');

  static String get apiBaseUrl {
    if (_envApiBaseUrl.isNotEmpty) return _envApiBaseUrl;
    if (_envLanHost.isNotEmpty) return 'http://$_envLanHost:8000/api';
    if (kReleaseMode) {
      throw StateError('Release builds require --dart-define=API_BASE_URL=https://...');
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000/api';
    }
    return 'http://127.0.0.1:8000/api';
  }
  static String validateApiBaseUrl(String value) {
    final uri = Uri.tryParse(value);
    if (kReleaseMode && (uri == null || uri.scheme != 'https')) {
      throw StateError('Release builds require an HTTPS API_BASE_URL.');
    }
    return value;
  }

  static const String appName = 'AurexSafe Vendor';
  static const String appTagline = 'بوابة التجار ومزودي حلول السلامة المعتمدين';
  static const String logoAsset = 'assets/branding/aurexsafe_vendor_logo.png';

  static const Duration splashMinimumDuration = Duration(milliseconds: 900);
  static const Duration apiTimeout = Duration(seconds: 20);

  static const String vendorTokenStorageKey = 'aurexsafe_vendor_access_token';

  // Auth & Password Recovery
  static const String vendorRegisterPath = '/vendor/register';
  static const String vendorLoginPath = '/vendor/login';
  static const String vendorOnboardingLoginPath = '/vendor/onboarding/login';
  static const String vendorForgotPasswordPath = '/vendor/forgot-password';
  static const String vendorVerifyResetCodePath = '/vendor/verify-reset-code';
  static const String vendorResetPasswordPath = '/vendor/reset-password';
  static const String vendorMePath = '/vendor/me';
  static const String vendorLogoutPath = '/vendor/logout';

  // Progressive KYB Onboarding & Compliance Vault
  static const String vendorOnboardingRequirementsPath = '/vendor/onboarding/requirements';
  static const String vendorOnboardingStatusPath = '/vendor/onboarding/status';
  static const String vendorOnboardingSendOtpPath = '/vendor/onboarding/contact/send-otp';
  static const String vendorOnboardingVerifyOtpPath = '/vendor/onboarding/contact/verify-otp';
  static const String vendorOnboardingBusinessTypePath = '/vendor/onboarding/business-type';
  static const String vendorOnboardingBusinessInfoPath = '/vendor/onboarding/business-info';
  static const String vendorOnboardingRepresentativePath = '/vendor/onboarding/representative';
  static const String vendorOnboardingDocumentsPath = '/vendor/onboarding/documents';
  static const String vendorOnboardingStoreSetupPath = '/vendor/onboarding/store-setup';
  static const String vendorOnboardingOperationsPath = '/vendor/onboarding/operations';
  static const String vendorOnboardingFinancialPath = '/vendor/onboarding/financial';
  static const String vendorOnboardingQualificationsPath = '/vendor/onboarding/category-qualifications';
  static const String vendorOnboardingSubmitPath = '/vendor/onboarding/submit';

  // Public Category Lookup
  static const String customerCategoriesPath = '/customer/categories';

  // Active Vendor Workspace
  static const String vendorDashboardPath = '/vendor/dashboard';
  static const String vendorProductsPath = '/vendor/products';
  static const String vendorServicesPath = '/vendor/services';
  static const String vendorInventoryPath = '/vendor/inventory';
  static const String vendorInventoryLocationsPath = '/vendor/inventory/locations';
  static const String vendorInventoryMovementsPath = '/vendor/inventory/movements';
  static const String vendorInventoryAdjustmentsPath = '/vendor/inventory/adjustments';
  static const String vendorInventoryExportPath = '/vendor/inventory/export';
  static const String vendorInventoryImportPath = '/vendor/inventory/import';

  static const String vendorOrdersPath = '/vendor/orders';
  static const String vendorServiceRequestsPath = '/vendor/service-requests';
  static const String vendorRfqsPath = '/vendor/rfqs';
  static const String vendorQuotationsPath = '/vendor/quotations';
  static const String vendorReturnsPath = '/vendor/returns';

  static const String vendorProfilePath = '/vendor/profile';
  static const String vendorStoreSettingsPath = '/vendor/store-settings';
  static const String vendorChangePasswordPath = '/vendor/change-password';
  static const String vendorWalletPath = '/vendor/wallet';
  static const String vendorWalletWithdrawalsPath = '/vendor/wallet/withdrawals';
  static const String vendorReportsPath = '/vendor/reports';
  static const String vendorReportsExportPath = '/vendor/reports/export';
  static const String vendorReportsPrintPath = '/vendor/reports/print';
  static const String vendorReportsSummaryPath = '/vendor/reports/summary';

  static const String vendorUploadsPath = '/vendor/uploads';
  static const String vendorChatPath = '/vendor/chat';
  static const String vendorNotificationsPath = '/vendor/notifications';
  static const String vendorComplaintsPath = '/vendor/complaints';
  static const String vendorChatbotPath = '/vendor/chatbot';
  static const String vendorChatbotHistoryPath = '/vendor/chatbot/history';
}

class AppColors {
  const AppColors._();

  // Executive Merchant SaaS Luxury Palette
  static const int electricViolet = 0xFF5B2EFF;
  static const int deepIndigo = 0xFF141146;
  static const int executiveNavy = 0xFF0E3C5F;
  static const int skyCyan = 0xFF38BDF8;
  static const int softLavender = 0xFFE8E0FF;
  static const int warmCanvas = 0xFFFAF8F5;
  static const int pureSurface = 0xFFFFFFFF;
  static const int elevatedTint = 0xFFF3F0EC;
  static const int hairlineBorder = 0xFFE6E2DC;
  static const int textPrimary = 0xFF151726;
  static const int textSecondary = 0xFF5E6478;
  static const int textMuted = 0xFF8C92A4;

  // Semantic Status Tokens
  static const int success = 0xFF10B981;
  static const int successBg = 0xFFECFDF5;
  static const int warning = 0xFFF59E0B;
  static const int warningBg = 0xFFFFFBEB;
  static const int error = 0xFFEF4444;
  static const int errorBg = 0xFFFEF2F2;
  static const int info = 0xFF0E3C5F;
  static const int infoBg = 0xFFEFF6FF;
  static const int goldAccent = 0xFFD99B26;

  // Backward-compatible aliases referenced by existing widgets
  static const int brandBurgundy = electricViolet;
  static const int darkBlue = deepIndigo;
  static const int warmGold = goldAccent;
  static const int orange = warning;
  static const int border = hairlineBorder;
  static const int surface = warmCanvas;
}
