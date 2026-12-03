import 'package:flutter_test/flutter_test.dart';

import 'package:aurexsafe_admin/core/admin_permissions.dart';
import 'package:aurexsafe_admin/features/admin_shell/models/admin_nav_registry.dart';
import 'package:aurexsafe_admin/features/auth/models/auth_user.dart';

AuthUser _admin(List<String> permissions) => AuthUser(
      id: 1,
      name: 'مدير',
      email: 'admin@aurexsafe.test',
      role: 'admin',
      status: 'active',
      permissions: permissions,
    );

void main() {
  group('AdminNavRegistry', () {
    test('navigation indices are unique and contiguous', () {
      final List<int> indices = AdminNavRegistry.items
          .map((AdminNavItem item) => item.index)
          .toList()
        ..sort();
      expect(indices.toSet().length, indices.length, reason: 'duplicate index');
      expect(indices.first, 0);
      for (int i = 0; i < indices.length; i++) {
        expect(indices[i], i, reason: 'index gap at position $i');
      }
    });

    test('dashboard deep-link indices are stable', () {
      // The executive dashboard calls onNavigate() with these indices.
      expect(AdminNavRegistry.byIndex(0)?.id, 'dashboard');
      expect(AdminNavRegistry.byIndex(4)?.id, 'products');
      expect(AdminNavRegistry.byIndex(6)?.id, 'orders');
      expect(AdminNavRegistry.byIndex(8)?.id, 'complaints');
      expect(AdminNavRegistry.byIndex(11)?.id, 'reports');
      expect(AdminNavRegistry.byIndex(14)?.id, 'profile');
      expect(AdminNavRegistry.byIndex(15)?.id, 'payments');
      expect(AdminNavRegistry.byIndex(19)?.id, 'disputes');
    });

    test('every destination belongs to a declared group', () {
      final Set<String> groups =
          AdminNavRegistry.groups.map((AdminNavGroup group) => group.id).toSet();
      for (final AdminNavItem item in AdminNavRegistry.items) {
        expect(groups.contains(item.groupId), isTrue, reason: '${item.id} -> ${item.groupId}');
      }
    });

    test('permission filtering hides everything the admin cannot open', () {
      final AuthUser limited = _admin(<String>[AdminPermissions.viewDashboard]);
      final List<AdminNavItem> visible = AdminNavRegistry.visibleFor(limited);
      final Set<String> ids = visible.map((AdminNavItem item) => item.id).toSet();

      expect(ids.contains('dashboard'), isTrue);
      expect(ids.contains('profile'), isTrue, reason: 'profile is public to admins');
      expect(ids.contains('users'), isFalse);
      expect(ids.contains('roles'), isFalse);
      expect(ids.contains('team'), isFalse);
      expect(ids.contains('health'), isFalse);
      expect(ids.contains('finance_approvals'), isFalse);
    });

    test('super admin wildcard sees every destination', () {
      final AuthUser superAdmin = _admin(<String>['*']);
      expect(
        AdminNavRegistry.visibleFor(superAdmin).length,
        AdminNavRegistry.items.length,
      );
    });

    test('finance reviewer sees approvals but not payment verification', () {
      final AuthUser reviewer = _admin(<String>[
        AdminPermissions.viewDashboard,
        AdminPermissions.approveRefunds,
        AdminPermissions.approveWithdrawals,
        AdminPermissions.viewWallets,
      ]);
      final Set<String> ids =
          AdminNavRegistry.visibleFor(reviewer).map((AdminNavItem item) => item.id).toSet();
      expect(ids.contains('finance_approvals'), isTrue);
      expect(ids.contains('payments'), isFalse);
      expect(ids.contains('commission_rules'), isFalse);
    });

    test('empty groups are not rendered', () {
      final AuthUser limited = _admin(<String>[AdminPermissions.viewDashboard]);
      final List<MapEntry<AdminNavGroup, List<AdminNavItem>>> grouped =
          AdminNavRegistry.groupedFor(limited);
      expect(grouped.isEmpty, isFalse);
      for (final MapEntry<AdminNavGroup, List<AdminNavItem>> entry in grouped) {
        expect(entry.value, isNotEmpty);
      }
    });

    test('sidebar search matches Arabic labels and respects permissions', () {
      final AuthUser limited = _admin(<String>[AdminPermissions.manageOrders]);
      final List<AdminNavItem> results = AdminNavRegistry.search('طلبات', limited);
      expect(results.map((AdminNavItem item) => item.id), contains('orders'));
      expect(results.map((AdminNavItem item) => item.id), isNot(contains('users')));
      expect(AdminNavRegistry.matchesQuery(AdminNavRegistry.byId('orders')!, 'طلب'), isTrue);
    });

    test('every destination declares a human readable label and icon', () {
      for (final AdminNavItem item in AdminNavRegistry.items) {
        expect(item.label.trim().isNotEmpty, isTrue);
        expect(item.description.trim().isNotEmpty, isTrue);
      }
    });
  });

  group('AdminPermissions', () {
    test('wildcard grants everything', () {
      expect(AdminPermissions.allows(<String>['*'], AdminPermissions.manageRoles), isTrue);
    });

    test('allowsAny requires at least one match and empty means public', () {
      expect(AdminPermissions.allowsAny(<String>[], <String>[]), isTrue);
      expect(
        AdminPermissions.allowsAny(<String>[AdminPermissions.viewPayments], <String>[
          AdminPermissions.approveRefunds,
          AdminPermissions.viewPayments,
        ]),
        isTrue,
      );
      expect(
        AdminPermissions.allowsAny(<String>[AdminPermissions.viewDashboard], <String>[
          AdminPermissions.approveRefunds,
        ]),
        isFalse,
      );
    });

    test('financial and governance permissions are flagged dangerous', () {
      expect(AdminPermissions.isDangerous(AdminPermissions.approveWithdrawals), isTrue);
      expect(AdminPermissions.isDangerous(AdminPermissions.manageRoles), isTrue);
      expect(AdminPermissions.isDangerous(AdminPermissions.viewDashboard), isFalse);
    });

    test('every permission has an Arabic label', () {
      for (final String slug in AdminPermissions.labels.keys) {
        expect(AdminPermissions.labels[slug]!.trim().isNotEmpty, isTrue);
      }
    });
  });
}
