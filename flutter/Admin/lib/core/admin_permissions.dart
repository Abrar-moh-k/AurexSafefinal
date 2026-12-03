/// Canonical admin permission slugs used by the Flutter admin workspace.
///
/// This file mirrors `backend/app/Support/AdminPermissionRegistry.php`. The
/// backend remains the only authority: these constants exist so screens never
/// hardcode a permission string inline and typo their own access rules.
/// `scripts/check_permission_parity.mjs` fails the build when the two drift.
class AdminPermissions {
  const AdminPermissions._();

  // Dashboard & analytics
  static const String viewDashboard = 'view-dashboard';
  static const String viewReports = 'view-reports';
  static const String exportReports = 'export-reports';

  // People
  static const String manageUsers = 'manage-users';
  static const String suspendUsers = 'suspend-users';
  static const String manageVendors = 'manage-vendors';
  static const String approveVendors = 'approve-vendors';
  static const String suspendVendors = 'suspend-vendors';

  // Catalog
  static const String manageCategories = 'manage-categories';
  static const String manageProducts = 'manage-products';
  static const String approveProducts = 'approve-products';
  static const String manageServices = 'manage-services';
  static const String approveServices = 'approve-services';

  // Operations
  static const String manageOrders = 'manage-orders';
  static const String manageServiceRequests = 'manage-service-requests';
  static const String manageDeliveryOps = 'manage-delivery-ops';
  static const String assignDeliveries = 'assign-deliveries';
  static const String manageDeliveryPayouts = 'manage-delivery-payouts';

  // Finance
  static const String viewPayments = 'view-payments';
  static const String managePayments = 'manage-payments';
  static const String verifyPayments = 'verify-payments';
  static const String viewCommissions = 'view-commissions';
  static const String manageCommissions = 'manage-commissions';
  static const String viewWallets = 'view-wallets';
  static const String manageWallets = 'manage-wallets';
  static const String manageRefunds = 'manage-refunds';
  static const String approveRefunds = 'approve-refunds';
  static const String manageWithdrawals = 'manage-withdrawals';
  static const String approveWithdrawals = 'approve-withdrawals';

  // Support & trust
  static const String manageComplaints = 'manage-complaints';
  static const String manageDisputes = 'manage-disputes';

  // Content & marketing
  static const String manageContent = 'manage-content';
  static const String manageBanners = 'manage-banners';
  static const String manageCoupons = 'manage-coupons';

  // Platform
  static const String manageNotifications = 'manage-notifications';
  static const String viewAuditLogs = 'view-audit-logs';
  static const String manageRoles = 'manage-roles';
  static const String manageAdminUsers = 'manage-admin-users';
  static const String manageSettings = 'manage-settings';
  static const String viewPlatformHealth = 'view-platform-health';
  static const String useAdminChatbot = 'use-admin-chatbot';

  /// Permissions that must never be granted casually (used for UI warnings).
  static const Set<String> dangerous = <String>{
    managePayments,
    verifyPayments,
    manageRefunds,
    approveRefunds,
    manageWithdrawals,
    approveWithdrawals,
    manageCommissions,
    manageWallets,
    manageDeliveryPayouts,
    manageRoles,
    manageAdminUsers,
    manageSettings,
    manageDisputes,
    viewAuditLogs,
    exportReports,
    approveVendors,
  };

  /// Arabic labels for the permission matrix / role editor.
  static const Map<String, String> labels = <String, String>{
    viewDashboard: 'عرض لوحة القيادة',
    viewReports: 'عرض التقارير',
    exportReports: 'تصدير التقارير',
    manageUsers: 'إدارة العملاء',
    suspendUsers: 'تعليق العملاء',
    manageVendors: 'إدارة التجار',
    approveVendors: 'اعتماد التجار',
    suspendVendors: 'تعليق التجار',
    manageCategories: 'إدارة التصنيفات',
    manageProducts: 'إدارة المنتجات',
    approveProducts: 'اعتماد المنتجات',
    manageServices: 'إدارة الخدمات',
    approveServices: 'اعتماد الخدمات',
    manageOrders: 'إدارة الطلبات',
    manageServiceRequests: 'إدارة طلبات الخدمات',
    manageDeliveryOps: 'عمليات التوصيل',
    assignDeliveries: 'إسناد الشحنات',
    manageDeliveryPayouts: 'تحويلات المندوبين',
    viewPayments: 'عرض المدفوعات',
    managePayments: 'اعتماد المدفوعات',
    verifyPayments: 'التحقق البنكي',
    viewCommissions: 'عرض العمولات',
    manageCommissions: 'إدارة العمولات',
    viewWallets: 'عرض المحافظ',
    manageWallets: 'تسويات المحافظ',
    manageRefunds: 'إنشاء الاستردادات',
    approveRefunds: 'اعتماد الاستردادات',
    manageWithdrawals: 'إنشاء السحوبات',
    approveWithdrawals: 'اعتماد السحوبات',
    manageComplaints: 'إدارة الشكاوى',
    manageDisputes: 'إدارة النزاعات',
    manageContent: 'إدارة المحتوى',
    manageBanners: 'إدارة البانرات',
    manageCoupons: 'إدارة الكوبونات',
    manageNotifications: 'الإشعارات الإدارية',
    viewAuditLogs: 'سجل التدقيق',
    manageRoles: 'إدارة الأدوار',
    manageAdminUsers: 'فريق الإدارة',
    manageSettings: 'إعدادات النظام',
    viewPlatformHealth: 'صحة المنصة',
    useAdminChatbot: 'المساعد الذكي',
  };

  static String labelOf(String slug) => labels[slug] ?? slug;

  static bool isDangerous(String slug) => dangerous.contains(slug);

  /// True when [granted] contains [required] or the wildcard used for legacy
  /// Super Admin sessions (`*`).
  static bool allows(List<String> granted, String required) =>
      granted.contains('*') || granted.contains(required);

  /// True when any of [anyOf] is granted; an empty requirement means public.
  static bool allowsAny(List<String> granted, List<String> anyOf) =>
      anyOf.isEmpty || anyOf.any((String permission) => allows(granted, permission));
}
