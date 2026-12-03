import 'package:flutter/material.dart';

import '../../../core/admin_permissions.dart';
import '../../auth/models/auth_user.dart';

/// A group of related admin destinations (one collapsible sidebar section).
class AdminNavGroup {
  const AdminNavGroup({
    required this.id,
    required this.label,
    required this.icon,
    this.defaultExpanded = true,
  });

  final String id;
  final String label;
  final IconData icon;
  final bool defaultExpanded;
}

/// One admin destination.
///
/// [index] is intentionally stable: the executive dashboard deep-links into
/// screens by index (`onNavigate(6)` opens orders), so indices must never be
/// renumbered. Append new destinations only.
class AdminNavItem {
  const AdminNavItem({
    required this.index,
    required this.id,
    required this.label,
    required this.description,
    required this.icon,
    required this.groupId,
    this.permissions = const <String>[],
    this.badgeKey,
    this.mobileTab,
    this.mobileIcon,
  });

  final int index;
  final String id;
  final String label;
  final String description;
  final IconData icon;
  final String groupId;

  /// Any-of permissions. Empty means "every admin can open it".
  final List<String> permissions;

  /// Key in `GET /admin/workspace/badges` that feeds the sidebar counter.
  final String? badgeKey;

  /// Optional slot in the mobile bottom bar (1..5).
  final int? mobileTab;
  final IconData? mobileIcon;

  bool get isPublic => permissions.isEmpty;
}

/// Single source of truth for the admin navigation tree.
class AdminNavRegistry {
  const AdminNavRegistry._();

  static const List<AdminNavGroup> groups = <AdminNavGroup>[
    AdminNavGroup(id: 'overview', label: 'القيادة', icon: Icons.space_dashboard_outlined),
    AdminNavGroup(id: 'people', label: 'المستخدمون والتجار', icon: Icons.groups_outlined),
    AdminNavGroup(id: 'catalog', label: 'الكتالوج', icon: Icons.inventory_2_outlined, defaultExpanded: false),
    AdminNavGroup(id: 'operations', label: 'العمليات والتوصيل', icon: Icons.local_shipping_outlined),
    AdminNavGroup(id: 'finance', label: 'النظام المالي', icon: Icons.account_balance_outlined),
    AdminNavGroup(id: 'support', label: 'الدعم والنزاعات', icon: Icons.support_agent_outlined),
    AdminNavGroup(id: 'marketing', label: 'التسويق', icon: Icons.campaign_outlined, defaultExpanded: false),
    AdminNavGroup(id: 'insights', label: 'التحليل والذكاء', icon: Icons.insights_outlined),
    AdminNavGroup(id: 'system', label: 'الحوكمة والنظام', icon: Icons.admin_panel_settings_outlined),
    AdminNavGroup(id: 'account', label: 'الحساب', icon: Icons.person_outline, defaultExpanded: false),
  ];

  /// Ordered by [AdminNavItem.index]. Indices 0..27 are the historical set and
  /// must stay stable; 28+ are additions.
  static const List<AdminNavItem> items = <AdminNavItem>[
    AdminNavItem(
      index: 0,
      id: 'dashboard',
      label: 'لوحة القيادة',
      description: 'المؤشرات التنفيذية والعمليات المعلقة والمخاطر.',
      icon: Icons.dashboard_outlined,
      groupId: 'overview',
      permissions: <String>[AdminPermissions.viewDashboard],
      mobileTab: 1,
      mobileIcon: Icons.home_rounded,
    ),
    AdminNavItem(
      index: 1,
      id: 'users',
      label: 'إدارة المستخدمين',
      description: 'حسابات العملاء وحالاتها ونشاطها.',
      icon: Icons.people_outline,
      groupId: 'people',
      permissions: <String>[AdminPermissions.manageUsers],
    ),
    AdminNavItem(
      index: 2,
      id: 'vendors',
      label: 'إدارة التجار',
      description: 'اعتماد التجار ووثائقهم ومتاجرهم.',
      icon: Icons.storefront_outlined,
      groupId: 'people',
      permissions: <String>[AdminPermissions.manageVendors],
      badgeKey: 'vendors',
    ),
    AdminNavItem(
      index: 3,
      id: 'categories',
      label: 'إدارة التصنيفات',
      description: 'شجرة تصنيفات السوق.',
      icon: Icons.category_outlined,
      groupId: 'catalog',
      permissions: <String>[AdminPermissions.manageCategories],
    ),
    AdminNavItem(
      index: 4,
      id: 'products',
      label: 'إدارة المنتجات',
      description: 'مراجعة المنتجات واعتمادها.',
      icon: Icons.inventory_2_outlined,
      groupId: 'catalog',
      permissions: <String>[AdminPermissions.manageProducts],
      badgeKey: 'products',
      mobileTab: 3,
      mobileIcon: Icons.inventory_2_rounded,
    ),
    AdminNavItem(
      index: 5,
      id: 'services',
      label: 'إدارة الخدمات',
      description: 'مراجعة الخدمات واعتمادها.',
      icon: Icons.handyman_outlined,
      groupId: 'catalog',
      permissions: <String>[AdminPermissions.manageServices],
      badgeKey: 'services',
    ),
    AdminNavItem(
      index: 6,
      id: 'orders',
      label: 'طلبات المنتجات',
      description: 'الطلبات وحالاتها والمدفوعات المرتبطة.',
      icon: Icons.shopping_cart_outlined,
      groupId: 'operations',
      permissions: <String>[AdminPermissions.manageOrders],
      badgeKey: 'orders',
      mobileTab: 2,
      mobileIcon: Icons.receipt_long_rounded,
    ),
    AdminNavItem(
      index: 7,
      id: 'service_requests',
      label: 'طلبات الخدمات',
      description: 'طلبات التركيب والصيانة.',
      icon: Icons.assignment_outlined,
      groupId: 'operations',
      permissions: <String>[AdminPermissions.manageServiceRequests],
      badgeKey: 'service_requests',
    ),
    AdminNavItem(
      index: 24,
      id: 'delivery',
      label: 'إدارة التوصيل والمندوبين',
      description: 'اعتماد المندوبين والشحنات.',
      icon: Icons.local_shipping_outlined,
      groupId: 'operations',
      permissions: <String>[AdminPermissions.manageOrders],
    ),
    AdminNavItem(
      index: 25,
      id: 'delivery_ops',
      label: 'مركز عمليات التوصيل',
      description: 'المناوبات والوثائق والبلاغات.',
      icon: Icons.hub_outlined,
      groupId: 'operations',
      permissions: <String>[AdminPermissions.manageDeliveryOps],
      badgeKey: 'delivery_documents',
    ),
    AdminNavItem(
      index: 26,
      id: 'delivery_payouts',
      label: 'تحويلات أرباح المندوبين',
      description: 'مراجعة واعتماد تحويلات المندوبين.',
      icon: Icons.account_balance_outlined,
      groupId: 'operations',
      permissions: <String>[AdminPermissions.manageDeliveryPayouts],
    ),
    AdminNavItem(
      index: 15,
      id: 'payments',
      label: 'المدفوعات',
      description: 'توثيق التحويلات البنكية ورفضها.',
      icon: Icons.payments_outlined,
      groupId: 'finance',
      permissions: <String>[AdminPermissions.viewPayments],
      badgeKey: 'payments',
    ),
    AdminNavItem(
      index: 16,
      id: 'commission_rules',
      label: 'قواعد العمولات',
      description: 'نسب وعمولات التجار والتصنيفات.',
      icon: Icons.percent_outlined,
      groupId: 'finance',
      permissions: <String>[AdminPermissions.manageCommissions],
    ),
    AdminNavItem(
      index: 17,
      id: 'commission_entries',
      label: 'دفتر العمولات',
      description: 'القيود المالية المرتبطة بالطلبات.',
      icon: Icons.receipt_long_outlined,
      groupId: 'finance',
      permissions: <String>[AdminPermissions.viewCommissions],
    ),
    AdminNavItem(
      index: 18,
      id: 'wallets',
      label: 'محافظ التجار',
      description: 'الأرصدة والحركات والسحوبات.',
      icon: Icons.account_balance_wallet_outlined,
      groupId: 'finance',
      permissions: <String>[AdminPermissions.viewWallets],
      badgeKey: 'withdrawals',
    ),
    AdminNavItem(
      index: 30,
      id: 'finance_approvals',
      label: 'اعتمادات مالية',
      description: 'طوابير الاسترداد والسحب مع فصل المهام والتسوية.',
      icon: Icons.fact_check_outlined,
      groupId: 'finance',
      permissions: <String>[
        AdminPermissions.approveRefunds,
        AdminPermissions.approveWithdrawals,
        AdminPermissions.manageRefunds,
        AdminPermissions.manageWithdrawals,
      ],
      badgeKey: 'refunds',
    ),
    AdminNavItem(
      index: 19,
      id: 'disputes',
      label: 'النزاعات المالية',
      description: 'فتح النزاعات وقراراتها.',
      icon: Icons.gavel_outlined,
      groupId: 'support',
      permissions: <String>[AdminPermissions.manageDisputes],
      badgeKey: 'disputes',
    ),
    AdminNavItem(
      index: 8,
      id: 'complaints',
      label: 'الشكاوى',
      description: 'متابعة الشكاوى والردود.',
      icon: Icons.report_problem_outlined,
      groupId: 'support',
      permissions: <String>[AdminPermissions.manageComplaints],
      badgeKey: 'complaints',
    ),
    AdminNavItem(
      index: 9,
      id: 'chats',
      label: 'المحادثات',
      description: 'الرقابة القرائية على محادثات الدعم.',
      icon: Icons.chat_bubble_outline,
      groupId: 'support',
      permissions: <String>[AdminPermissions.manageComplaints],
    ),
    AdminNavItem(
      index: 10,
      id: 'notifications',
      label: 'الإشعارات',
      description: 'التنبيهات الإدارية المرتبطة بالأحداث.',
      icon: Icons.notifications_none,
      groupId: 'support',
      permissions: <String>[AdminPermissions.manageNotifications],
      badgeKey: 'notifications',
    ),
    AdminNavItem(
      index: 20,
      id: 'coupons',
      label: 'الكوبونات',
      description: 'أكواد الخصم وحدودها.',
      icon: Icons.discount_outlined,
      groupId: 'marketing',
      permissions: <String>[AdminPermissions.manageCoupons],
    ),
    AdminNavItem(
      index: 21,
      id: 'banners',
      label: 'البانرات',
      description: 'محتوى الواجهة الرئيسية.',
      icon: Icons.image_outlined,
      groupId: 'marketing',
      permissions: <String>[AdminPermissions.manageBanners],
    ),
    AdminNavItem(
      index: 11,
      id: 'reports',
      label: 'التقارير',
      description: 'تحليلات المبيعات والمالية والتشغيل.',
      icon: Icons.analytics_outlined,
      groupId: 'insights',
      permissions: <String>[AdminPermissions.viewReports],
      mobileTab: 4,
      mobileIcon: Icons.bar_chart_rounded,
    ),
    AdminNavItem(
      index: 22,
      id: 'audit_logs',
      label: 'سجل التدقيق',
      description: 'كل إجراء إداري حساس.',
      icon: Icons.history_outlined,
      groupId: 'insights',
      permissions: <String>[AdminPermissions.viewAuditLogs],
    ),
    AdminNavItem(
      index: 23,
      id: 'chatbot',
      label: 'المساعد الذكي',
      description: 'تحليل المنصة ضمن صلاحياتك.',
      icon: Icons.smart_toy_outlined,
      groupId: 'insights',
      permissions: <String>[AdminPermissions.useAdminChatbot, AdminPermissions.viewDashboard],
    ),
    AdminNavItem(
      index: 12,
      id: 'settings',
      label: 'إعدادات النظام',
      description: 'إعدادات المنصة والسياسات.',
      icon: Icons.settings_outlined,
      groupId: 'system',
      permissions: <String>[AdminPermissions.manageSettings],
    ),
    AdminNavItem(
      index: 13,
      id: 'roles',
      label: 'الأدوار والصلاحيات',
      description: 'تعريف الأدوار ومنح الصلاحيات.',
      icon: Icons.admin_panel_settings_outlined,
      groupId: 'system',
      permissions: <String>[AdminPermissions.manageRoles],
    ),
    AdminNavItem(
      index: 27,
      id: 'permission_matrix',
      label: 'مصفوفة الصلاحيات',
      description: 'مقارنة وتعديل صلاحيات الأدوار.',
      icon: Icons.grid_on_outlined,
      groupId: 'system',
      permissions: <String>[AdminPermissions.manageRoles],
    ),
    AdminNavItem(
      index: 28,
      id: 'team',
      label: 'فريق الإدارة',
      description: 'حسابات الإدارة وأدوارها وجلساتها.',
      icon: Icons.manage_accounts_outlined,
      groupId: 'system',
      permissions: <String>[AdminPermissions.manageAdminUsers],
      badgeKey: 'team',
    ),
    AdminNavItem(
      index: 29,
      id: 'health',
      label: 'صحة المنصة',
      description: 'حالة الخدمات وقاعدة البيانات والطابور.',
      icon: Icons.monitor_heart_outlined,
      groupId: 'system',
      permissions: <String>[AdminPermissions.viewPlatformHealth],
    ),
    AdminNavItem(
      index: 14,
      id: 'profile',
      label: 'الملف الشخصي',
      description: 'بياناتك وجلساتك النشطة.',
      icon: Icons.person_outline,
      groupId: 'account',
      mobileTab: 5,
      mobileIcon: Icons.person_rounded,
    ),
  ];

  static AdminNavItem? byIndex(int index) {
    for (final AdminNavItem item in items) {
      if (item.index == index) return item;
    }
    return null;
  }

  static AdminNavItem? byId(String id) {
    for (final AdminNavItem item in items) {
      if (item.id == id) return item;
    }
    return null;
  }

  static AdminNavGroup? groupOf(AdminNavItem item) {
    for (final AdminNavGroup group in groups) {
      if (group.id == item.groupId) return group;
    }
    return null;
  }

  /// The destinations [user] may open. Nothing else is ever rendered, so the
  /// sidebar can never link to a screen the API would reject.
  static List<AdminNavItem> visibleFor(AuthUser? user) {
    if (user == null) return const <AdminNavItem>[];
    final List<AdminNavItem> visible = items
        .where((AdminNavItem item) => AdminPermissions.allowsAny(user.permissions, item.permissions))
        .toList()
      ..sort((AdminNavItem a, AdminNavItem b) => a.index.compareTo(b.index));
    return visible;
  }

  /// Visible destinations grouped, preserving registry group order. Empty
  /// groups are dropped so the sidebar never shows a header with no items.
  static List<MapEntry<AdminNavGroup, List<AdminNavItem>>> groupedFor(AuthUser? user) {
    final List<AdminNavItem> visible = visibleFor(user);
    final List<MapEntry<AdminNavGroup, List<AdminNavItem>>> result =
        <MapEntry<AdminNavGroup, List<AdminNavItem>>>[];
    for (final AdminNavGroup group in groups) {
      final List<AdminNavItem> members =
          visible.where((AdminNavItem item) => item.groupId == group.id).toList();
      if (members.isNotEmpty) {
        result.add(MapEntry<AdminNavGroup, List<AdminNavItem>>(group, members));
      }
    }
    return result;
  }

  /// True when [item] matches the sidebar search [query] (label, description
  /// or id, tolerant of Arabic letter variants).
  static bool matchesQuery(AdminNavItem item, String query) {
    final String needle = _normalize(query);
    if (needle.isEmpty) return true;
    return _normalize(item.label).contains(needle) ||
        _normalize(item.description).contains(needle) ||
        _normalize(item.id).contains(needle);
  }

  /// Case/diacritic-insensitive search restricted to what [user] may open.
  static List<AdminNavItem> search(String query, AuthUser? user) =>
      visibleFor(user).where((AdminNavItem item) => matchesQuery(item, query)).toList();

  static String _normalize(String value) {
    const Map<String, String> replacements = <String, String>{
      'أ': 'ا',
      'إ': 'ا',
      'آ': 'ا',
      'ى': 'ي',
      'ة': 'ه',
      'ـ': '',
    };
    String result = value.trim().toLowerCase();
    replacements.forEach((String from, String to) {
      result = result.replaceAll(from, to);
    });
    return result;
  }
}
