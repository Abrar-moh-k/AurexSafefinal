import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../admin_auth/controllers/admin_auth_controller.dart';
import '../../admin_chatbot/admin_chatbot.dart';
import '../../admin_catalog/screens/admin_catalog_screens.dart';
import '../../admin_content/screens/admin_content_screens.dart';
import '../../admin_dashboard/screens/admin_dashboard_screen.dart';
import '../../admin_delivery/screens/admin_delivery_ops_screens.dart';
import '../../admin_delivery/screens/admin_delivery_screen.dart';
import '../../admin_finance/screens/admin_finance_screens.dart';
import '../../admin_finance/screens/finance_approvals_screen.dart';
import '../../admin_management/screens/admin_management_screens.dart';
import '../../admin_orders/screens/admin_order_screens.dart';
import '../../admin_support/screens/admin_support_screens.dart';
import '../../admin_system/screens/admin_permission_matrix_screen.dart';
import '../../admin_system/screens/admin_system_screens.dart';
import '../../admin_system/screens/admin_team_screen.dart';
import '../../admin_system/screens/platform_health_screen.dart';
import '../models/admin_nav_registry.dart';
import '../services/admin_workspace_service.dart';
import '../widgets/global_search_dialog.dart';

/// Enterprise admin workspace.
///
/// Composition rules:
///  - the sidebar only renders destinations the admin may actually open,
///  - every destination resolves through [AdminNavRegistry] by its stable index,
///  - navigation indices are part of the contract with the dashboard deep links.
class AdminShellScreen extends StatefulWidget {
  const AdminShellScreen({super.key, required this.controller});

  final AdminAuthController controller;

  @override
  State<AdminShellScreen> createState() => _AdminShellScreenState();
}

class _AdminShellScreenState extends State<AdminShellScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final AdminWorkspaceService _workspace = AdminWorkspaceService();

  int _selectedIndex = 0;
  bool _railCollapsed = false;
  bool _badgesLoading = true;
  Map<String, int> _badges = <String, int>{};
  final Set<String> _collapsedGroups = <String>{};
  String _navQuery = '';

  @override
  void initState() {
    super.initState();
    for (final AdminNavGroup group in AdminNavRegistry.groups) {
      if (!group.defaultExpanded) _collapsedGroups.add(group.id);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadBadges());
  }


  Future<void> _loadBadges() async {
    try {
      final Map<String, int> badges = await _workspace.fetchBadges();
      if (!mounted) return;
      setState(() {
        _badges = badges;
        _badgesLoading = false;
      });
    } catch (_) {
      // Badges are an enhancement; a failure must never break navigation.
      if (!mounted) return;
      setState(() => _badgesLoading = false);
    }
  }

  List<AdminNavItem> get _visibleItems => AdminNavRegistry.visibleFor(widget.controller.user);

  AdminNavItem? get _activeItem {
    final List<AdminNavItem> visible = _visibleItems;
    if (visible.isEmpty) return null;
    for (final AdminNavItem item in visible) {
      if (item.index == _selectedIndex) return item;
    }
    return visible.first;
  }

  void _selectIndex(int target, {bool closeDrawer = false}) {
    final bool allowed = _visibleItems.any((AdminNavItem item) => item.index == target);
    if (!allowed) return;
    setState(() => _selectedIndex = target);
    if (closeDrawer && (_scaffoldKey.currentState?.isDrawerOpen ?? false)) {
      _scaffoldKey.currentState?.closeDrawer();
    }
    // Refresh counters after moving around: approvals change the numbers.
    _loadBadges();
  }

  void _openScreenId(String id) {
    final AdminNavItem? item = AdminNavRegistry.byId(id);
    if (item == null) return;
    _selectIndex(item.index, closeDrawer: true);
  }

  @override
  Widget build(BuildContext context) {
    final AdminNavItem? active = _activeItem;
    final Size size = MediaQuery.sizeOf(context);
    final bool isDesktop = size.width >= 1180;
    final bool isTablet = size.width >= 900 && size.width < 1180;
    final bool showRail = isDesktop && _railCollapsed;
    final bool showPermanentSidebar = isDesktop || isTablet;

    if (_visibleItems.isEmpty) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Icon(Icons.lock_outline_rounded, size: 48, color: Color(AppColors.error)),
                const SizedBox(height: 12),
                const Text('لا تملك أي صلاحية إدارية بعد.', style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                const Text('اطلب من مسؤول أعلى إسناد دور مناسب لحسابك.', textAlign: TextAlign.center),
                const SizedBox(height: 16),
                OutlinedButton(onPressed: _confirmLogout, child: const Text('تسجيل الخروج')),
              ],
            ),
          ),
        ),
      );
    }

    final Widget content = _screenFor(active?.index ?? 0);

    return Scaffold(
      key: _scaffoldKey,
      drawer: showPermanentSidebar
          ? null
          : Drawer(
              width: size.width < 420 ? size.width * 0.9 : 300,
              child: _Sidebar(
                items: _visibleItems,
                selectedIndex: active?.index ?? 0,
                collapsed: false,
                badges: _badges,
                badgesLoading: _badgesLoading,
                query: _navQuery,
                onQueryChanged: (String value) => setState(() => _navQuery = value),
                collapsedGroups: _collapsedGroups,
                onToggleGroup: _toggleGroup,
                onSelected: (int index) => _selectIndex(index, closeDrawer: true),
                onCollapseToggle: null,
              ),
            ),
      body: SafeArea(
        child: Row(
          children: <Widget>[
            if (showPermanentSidebar)
              _Sidebar(
                items: _visibleItems,
                selectedIndex: active?.index ?? 0,
                collapsed: showRail,
                badges: _badges,
                badgesLoading: _badgesLoading,
                query: _navQuery,
                onQueryChanged: (String value) => setState(() => _navQuery = value),
                collapsedGroups: _collapsedGroups,
                onToggleGroup: _toggleGroup,
                onSelected: _selectIndex,
                onCollapseToggle: () => setState(() => _railCollapsed = !_railCollapsed),
              ),
            Expanded(
              child: Column(
                children: <Widget>[
                  _TopBar(
                    user: widget.controller.user,
                    activeItem: active,
                    showMenuButton: !showPermanentSidebar,
                    onOpenDrawer: () => _scaffoldKey.currentState?.openDrawer(),
                    onSearch: () => showAdminGlobalSearch(context, onOpenScreen: _openScreenId),
                    onNotifications: () {
                      final AdminNavItem? notifications = AdminNavRegistry.byId('notifications');
                      if (notifications != null) _selectIndex(notifications.index);
                    },
                    unreadNotifications: _badges['notifications'] ?? 0,
                    onProfile: () {
                      final AdminNavItem? profile = AdminNavRegistry.byId('profile');
                      if (profile != null) _selectIndex(profile.index);
                    },
                    onSettings: () {
                      final AdminNavItem? settings = AdminNavRegistry.byId('settings');
                      if (settings != null) _selectIndex(settings.index);
                    },
                    onLogout: _confirmLogout,
                  ),
                  Expanded(
                    child: Container(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? const Color(0xFF11131A)
                          : const Color(AppColors.background),
                      child: content,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: showPermanentSidebar ? null : _MobileBottomNav(
        items: _mobileItems(),
        activeIndex: active?.index ?? 0,
        onSelected: _selectIndex,
      ),
    );
  }

  void _toggleGroup(String groupId) {
    setState(() {
      if (_collapsedGroups.contains(groupId)) {
        _collapsedGroups.remove(groupId);
      } else {
        _collapsedGroups.add(groupId);
      }
    });
  }

  List<AdminNavItem> _mobileItems() {
    final List<AdminNavItem> candidates = _visibleItems
        .where((AdminNavItem item) => item.mobileTab != null)
        .toList()
      ..sort((AdminNavItem a, AdminNavItem b) => (a.mobileTab ?? 99).compareTo(b.mobileTab ?? 99));
    if (candidates.length >= 3) return candidates;
    // Fallback: first five visible destinations so the bar is never empty.
    return _visibleItems.take(5).toList();
  }

  /// Resolves a stable navigation index to its screen. Indices are part of the
  /// public contract (the dashboard deep-links with them) — append, never reorder.
  Widget _screenFor(int index) {
    switch (index) {
      case 0:
        return AdminDashboardScreen(
          onNavigate: (int target) => _selectIndex(target),
        );
      case 1:
        return const ManageUsersScreen();
      case 2:
        return const ManageVendorsScreen();
      case 3:
        return const ManageCategoriesScreen();
      case 4:
        return const ManageProductsScreen();
      case 5:
        return const ManageServicesScreen();
      case 6:
        return const ManageOrdersScreen();
      case 7:
        return const ManageServiceRequestsScreen();
      case 8:
        return const ManageComplaintsScreen();
      case 9:
        return const ManageChatScreen();
      case 10:
        return const ManageNotificationsScreen();
      case 11:
        return const AdminReportsScreen();
      case 12:
        return const AdminSettingsScreen();
      case 13:
        return const RolesPermissionsScreen();
      case 14:
        return const AdminProfileScreen();
      case 15:
        return const ManagePaymentsScreen();
      case 16:
        return const ManageCommissionRulesScreen();
      case 17:
        return const ManageCommissionEntriesScreen();
      case 18:
        return const ManageWalletsScreen();
      case 19:
        return const ManageDisputesScreen();
      case 20:
        return const ManageCouponsScreen();
      case 21:
        return const ManageBannersScreen();
      case 22:
        return const AuditLogsScreen();
      case 23:
        return const AdminChatbotScreen();
      case 24:
        return const AdminDeliveryManagementScreen();
      case 25:
        return const Scaffold(
          backgroundColor: Color(AppColors.background),
          body: DeliveryOpsScreen(),
        );
      case 26:
        return const Scaffold(
          backgroundColor: Color(AppColors.background),
          body: DeliveryOpsScreen(initialTab: 4),
        );
      case 27:
        return const AdminPermissionMatrixScreen();
      case 28:
        return const AdminTeamScreen();
      case 29:
        return const PlatformHealthScreen();
      case 30:
        return FinanceApprovalsScreen(currentUserId: widget.controller.user?.id);
      default:
        return const _UnknownScreen();
    }
  }

  Future<void> _confirmLogout() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تسجيل الخروج'),
          content: const Text(
            'هل أنت متأكد أنك تريد تسجيل الخروج من لوحة الإدارة؟ سيتم إنهاء جلسة الإدارة الحالية.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: FilledButton.styleFrom(backgroundColor: const Color(AppColors.error)),
              child: const Text('تسجيل الخروج'),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true && mounted) {
      await widget.controller.logout();
    }
  }
}

class _UnknownScreen extends StatelessWidget {
  const _UnknownScreen();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Text('تعذر تحديد الشاشة المطلوبة. اختر قسماً من القائمة الجانبية.'),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Sidebar
// ---------------------------------------------------------------------------

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.items,
    required this.selectedIndex,
    required this.collapsed,
    required this.badges,
    required this.badgesLoading,
    required this.query,
    required this.onQueryChanged,
    required this.collapsedGroups,
    required this.onToggleGroup,
    required this.onSelected,
    required this.onCollapseToggle,
  });

  final List<AdminNavItem> items;
  final int selectedIndex;
  final bool collapsed;
  final Map<String, int> badges;
  final bool badgesLoading;
  final String query;
  final ValueChanged<String> onQueryChanged;
  final Set<String> collapsedGroups;
  final ValueChanged<String> onToggleGroup;
  final ValueChanged<int> onSelected;
  final VoidCallback? onCollapseToggle;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;
    final Color background = isDark ? theme.colorScheme.surfaceContainerHighest : Colors.white;
    final Color border = theme.colorScheme.outline;
    final double width = collapsed ? 78 : 274;

    final String normalizedQuery = query.trim();
    final List<AdminNavItem> filtered = normalizedQuery.isEmpty
        ? items
        : items.where((AdminNavItem item) => AdminNavRegistry.matchesQuery(item, normalizedQuery)).toList();

    final List<MapEntry<AdminNavGroup, List<AdminNavItem>>> grouped =
        <MapEntry<AdminNavGroup, List<AdminNavItem>>>[];
    if (normalizedQuery.isEmpty) {
      for (final AdminNavGroup group in AdminNavRegistry.groups) {
        final List<AdminNavItem> members =
            filtered.where((AdminNavItem item) => item.groupId == group.id).toList();
        if (members.isNotEmpty) {
          grouped.add(MapEntry<AdminNavGroup, List<AdminNavItem>>(group, members));
        }
      }
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: width,
      decoration: BoxDecoration(
        color: background,
        border: Border(left: BorderSide(color: border.withOpacity(0.8))),
      ),
      child: SafeArea(
        child: Column(
          children: <Widget>[
            _sidebarHeader(theme, isDark),
            Divider(color: border.withOpacity(0.7), height: 1),
            if (!collapsed)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
                child: TextField(
                  onChanged: onQueryChanged,
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: 'بحث في القائمة…',
                    prefixIcon: const Icon(Icons.search_rounded, size: 18),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ),
            Expanded(
              child: normalizedQuery.isEmpty
                  ? ListView(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      children: <Widget>[
                        for (final MapEntry<AdminNavGroup, List<AdminNavItem>> entry in grouped)
                          ..._groupSection(theme, entry.key, entry.value),
                      ],
                    )
                  : ListView(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      children: <Widget>[
                        if (filtered.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(20),
                            child: Text('لا أقسام مطابقة.', textAlign: TextAlign.center),
                          ),
                        for (final AdminNavItem item in filtered)
                          _tile(theme, item, selected: item.index == selectedIndex),
                      ],
                    ),
            ),
            if (onCollapseToggle != null)
              Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  children: <Widget>[
                    if (!collapsed)
                      Expanded(
                        child: Text(
                          badgesLoading ? 'جارٍ تحديث العدادات…' : '${items.length} قسماً متاحاً',
                          style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurfaceVariant),
                        ),
                      ),
                    IconButton(
                      tooltip: collapsed ? 'توسيع القائمة' : 'طي القائمة',
                      onPressed: onCollapseToggle,
                      icon: Icon(collapsed ? Icons.chevron_left_rounded : Icons.chevron_right_rounded),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _sidebarHeader(ThemeData theme, bool isDark) {
    if (collapsed) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Center(
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(AppColors.brandBurgundy),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.shield_outlined, color: Colors.white, size: 22),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 14, 8, 12),
      child: Row(
        children: <Widget>[
          Image.asset(
            'assets/branding/aurexsafe_admin_logo.jpg',
            height: 46,
            fit: BoxFit.contain,
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(AppColors.brandBurgundy).withOpacity(0.10),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              'Admin',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: Color(AppColors.brandBurgundy),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _groupSection(ThemeData theme, AdminNavGroup group, List<AdminNavItem> members) {
    final bool isCollapsed = collapsedGroups.contains(group.id);
    if (collapsed) {
      return <Widget>[
        Divider(height: 14, color: theme.colorScheme.outline.withOpacity(0.3)),
        for (final AdminNavItem item in members)
          _tile(theme, item, selected: item.index == selectedIndex),
      ];
    }
    return <Widget>[
      InkWell(
        onTap: () => onToggleGroup(group.id),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 4),
          child: Row(
            children: <Widget>[
              Icon(group.icon, size: 14, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  group.label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.2,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              Icon(
                isCollapsed ? Icons.expand_more_rounded : Icons.expand_less_rounded,
                size: 16,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
      if (!isCollapsed)
        for (final AdminNavItem item in members)
          _tile(theme, item, selected: item.index == selectedIndex),
    ];
  }

  Widget _tile(ThemeData theme, AdminNavItem item, {required bool selected}) {
    final bool isDark = theme.brightness == Brightness.dark;
    final Color activeBg = isDark ? const Color(0xFF1E2949) : const Color(0xFFEEF2FF);
    final Color activeAccent = isDark ? const Color(0xFF7B9BFF) : const Color(AppColors.brandBurgundy);
    final Color normalText = theme.colorScheme.onSurface;
    final Color mutedIcon = theme.colorScheme.onSurfaceVariant;
    final int? badge = item.badgeKey == null ? null : badges[item.badgeKey!];
    final bool showBadge = badge != null && badge > 0;

    final Widget body = Container(
      padding: EdgeInsets.symmetric(horizontal: collapsed ? 0 : 12, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(11),
        border: selected
            ? Border(right: BorderSide(color: activeAccent, width: 3.5))
            : null,
      ),
      child: Row(
        mainAxisAlignment: collapsed ? MainAxisAlignment.center : MainAxisAlignment.start,
        children: <Widget>[
          Icon(item.icon, size: 20, color: selected ? activeAccent : mutedIcon),
          if (!collapsed) ...<Widget>[
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  color: selected ? activeAccent : normalText,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                ),
              ),
            ),
            if (showBadge)
              Container(
                constraints: const BoxConstraints(minWidth: 20),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: selected ? activeAccent : const Color(AppColors.error).withOpacity(0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  badge > 99 ? '99+' : '$badge',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: selected ? Colors.white : const Color(AppColors.error),
                  ),
                ),
              ),
          ],
        ],
      ),
    );

    final Widget tappable = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1.5),
      child: Material(
        color: selected ? activeBg : Colors.transparent,
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: () => onSelected(item.index),
          child: body,
        ),
      ),
    );

    if (!collapsed) return tappable;

    return Tooltip(
      message: showBadge ? '${item.label} ($badge)' : item.label,
      waitDuration: const Duration(milliseconds: 400),
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          tappable,
          if (showBadge)
            Positioned(
              top: 2,
              left: 4,
              child: Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: Color(AppColors.error),
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Top bar
// ---------------------------------------------------------------------------

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.user,
    required this.activeItem,
    required this.showMenuButton,
    required this.onOpenDrawer,
    required this.onSearch,
    required this.onNotifications,
    required this.unreadNotifications,
    required this.onProfile,
    required this.onSettings,
    required this.onLogout,
  });

  final dynamic user;
  final AdminNavItem? activeItem;
  final bool showMenuButton;
  final VoidCallback onOpenDrawer;
  final VoidCallback onSearch;
  final VoidCallback onNotifications;
  final int unreadNotifications;
  final VoidCallback onProfile;
  final VoidCallback onSettings;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;
    final Color barBg = isDark ? theme.colorScheme.surfaceContainerHighest : Colors.white;
    final Color borderColor = theme.colorScheme.outline;
    final Color primaryText = theme.colorScheme.onSurface;
    final Color secondaryText = theme.colorScheme.onSurfaceVariant;
    final double width = MediaQuery.sizeOf(context).width;
    final bool compact = width < 760;

    final String name = (user?.name?.toString().trim().isNotEmpty == true)
        ? user!.name.toString().trim()
        : 'مدير النظام';
    final String initial = name.characters.isEmpty ? 'A' : name.characters.first.toUpperCase();
    final AdminNavGroup? group = activeItem == null ? null : AdminNavRegistry.groupOf(activeItem!);

    return Material(
      color: barBg,
      elevation: 0,
      child: Container(
        decoration: BoxDecoration(
          color: barBg,
          border: Border(bottom: BorderSide(color: borderColor.withOpacity(0.75))),
        ),
        padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 18, vertical: 8),
        child: Row(
          children: <Widget>[
            if (showMenuButton) ...<Widget>[
              IconButton(
                onPressed: onOpenDrawer,
                icon: const Icon(Icons.menu_rounded),
                tooltip: 'القائمة الجانبية',
              ),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (!compact)
                    Text(
                      '${group?.label ?? 'لوحة الإدارة'} / ${activeItem?.label ?? ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: secondaryText),
                    ),
                  Text(
                    activeItem?.label ?? 'لوحة الإدارة',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: compact ? 15 : 17,
                      fontWeight: FontWeight.w800,
                      color: primaryText,
                    ),
                  ),
                ],
              ),
            ),
            if (width >= 900)
              _SearchBox(onTap: onSearch)
            else
              IconButton(
                tooltip: 'البحث الشامل',
                onPressed: onSearch,
                icon: const Icon(Icons.search_rounded),
              ),
            const SizedBox(width: 4),
            Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                IconButton(
                  tooltip: 'الإشعارات',
                  onPressed: onNotifications,
                  icon: const Icon(Icons.notifications_none_rounded),
                ),
                if (unreadNotifications > 0)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                      constraints: const BoxConstraints(minWidth: 16),
                      decoration: BoxDecoration(
                        color: const Color(AppColors.error),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        unreadNotifications > 99 ? '99+' : '$unreadNotifications',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
              ],
            ),
            IconButton(
              tooltip: isDark ? 'الوضع الفاتح' : 'الوضع الداكن',
              onPressed: AppTheme.toggleThemeMode,
              icon: Icon(isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
            ),
            const SizedBox(width: 4),
            PopupMenuButton<String>(
              tooltip: 'خيارات الحساب',
              onSelected: (String value) {
                switch (value) {
                  case 'profile':
                    onProfile();
                    break;
                  case 'settings':
                    onSettings();
                    break;
                  case 'logout':
                    onLogout();
                    break;
                }
              },
              itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                PopupMenuItem<String>(
                  enabled: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(name, style: TextStyle(fontWeight: FontWeight.w800, color: primaryText)),
                      Text(
                        (user?.email?.toString().isNotEmpty == true) ? user!.email.toString() : 'حساب إداري',
                        style: TextStyle(fontSize: 11, color: secondaryText),
                      ),
                    ],
                  ),
                ),
                const PopupMenuDivider(),
                const PopupMenuItem<String>(value: 'profile', child: Text('الملف الشخصي')),
                const PopupMenuItem<String>(value: 'settings', child: Text('إعدادات الحساب')),
                const PopupMenuDivider(),
                const PopupMenuItem<String>(value: 'logout', child: Text('تسجيل الخروج')),
              ],
              child: CircleAvatar(
                radius: 18,
                backgroundColor: isDark ? const Color(0xFF1E2949) : const Color(0xFFEEF2FF),
                child: Text(
                  initial,
                  style: const TextStyle(
                    color: Color(AppColors.brandBurgundy),
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchBox extends StatelessWidget {
  const _SearchBox({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 250,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: theme.colorScheme.outline),
        ),
        child: Row(
          children: <Widget>[
            Icon(Icons.search_rounded, size: 17, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'بحث شامل…',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.5, color: theme.colorScheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Mobile bottom navigation
// ---------------------------------------------------------------------------

class _MobileBottomNav extends StatelessWidget {
  const _MobileBottomNav({
    required this.items,
    required this.activeIndex,
    required this.onSelected,
  });

  final List<AdminNavItem> items;
  final int activeIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    const Color activeColor = Color(AppColors.brandBurgundy);
    final Color inactiveColor = isDark ? const Color(0xFF8C96B2) : const Color(0xFF9BA3B8);
    if (items.isEmpty) return const SizedBox.shrink();

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF181B24) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 18,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: <Widget>[
              for (final AdminNavItem item in items)
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => onSelected(item.index),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Icon(
                            item.mobileIcon ?? item.icon,
                            size: 22,
                            color: activeIndex == item.index ? activeColor : inactiveColor,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight:
                                  activeIndex == item.index ? FontWeight.w800 : FontWeight.w500,
                              color: activeIndex == item.index ? activeColor : inactiveColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
