from pathlib import Path
from tree_sitter import Language, Parser
import tree_sitter_dart
import re

base = Path('/home/ubuntu/AurexSafe-integration/flutter/lib')
files = list((base / 'features' / 'admin_auth').rglob('*.dart')) + list((base / 'features' / 'admin_shell').rglob('*.dart')) + list((base / 'features' / 'admin_dashboard').rglob('*.dart')) + list((base / 'features' / 'admin_management').rglob('*.dart')) + list((base / 'features' / 'admin_catalog').rglob('*.dart')) + list((base / 'features' / 'admin_orders').rglob('*.dart')) + list((base / 'features' / 'admin_support').rglob('*.dart')) + list((base / 'features' / 'admin_system').rglob('*.dart')) + list((base / 'features' / 'admin_finance').rglob('*.dart')) + list((base / 'features' / 'admin_content').rglob('*.dart')) + list((base / 'features' / 'vendor_auth').rglob('*.dart')) + list((base / 'features' / 'vendor_catalog').rglob('*.dart')) + list((base / 'features' / 'vendor_operations').rglob('*.dart')) + list((base / 'features' / 'vendor_chatbot').rglob('*.dart')) + list((base / 'features' / 'vendor_account').rglob('*.dart')) + list((base / 'features' / 'vendor_reports').rglob('*.dart')) + list((base / 'features' / 'vendor_communication').rglob('*.dart')) + [base / 'admin_main.dart', base / 'vendor_main.dart', base / 'core' / 'constants' / 'app_constants.dart', base / 'core' / 'storage' / 'token_storage.dart']
parser = Parser(Language(tree_sitter_dart.language()))
errors = []
for path in files:
    tree = parser.parse(path.read_bytes())
    if tree.root_node.has_error:
        nodes = []
        def walk(node):
            if node.type == 'ERROR' or (node.has_error and not node.children): nodes.append(f'{node.type}@{node.start_point}')
            for child in node.children: walk(child)
        walk(tree.root_node)
        errors.append(f'{path}: Dart syntax error {nodes[:10]}')
    text = path.read_text(encoding='utf-8')
    for import_path in re.findall(r"import '([^']+)';", text):
        if (import_path.startswith('../') or import_path.startswith('./')) and not (path.parent / import_path).resolve().exists(): errors.append(f'{path}: missing local import {import_path}')
required = {
    base / 'admin_main.dart': ['AurexSafeAdminApp', 'AdminAuthController', 'AdminShellScreen'],
    base / 'vendor_main.dart': ['AurexSafeVendorApp', 'VendorAuthController', 'VendorLoginScreen', 'VendorDashboardPlaceholder'],
    base / 'features' / 'vendor_auth' / 'services' / 'vendor_auth_service.dart': ['vendorLoginPath', 'vendorRegisterPath', 'vendorForgotPasswordPath', 'vendorResetPasswordPath'],
    base / 'features' / 'vendor_auth' / 'controllers' / 'vendor_auth_controller.dart': ['VendorAuthController', 'pendingApproval', 'rejected'],
    base / 'features' / 'vendor_auth' / 'screens' / 'vendor_auth_screens.dart': ['VendorLoginScreen', 'VendorRegisterScreen', 'VendorForgotPasswordScreen', 'VendorVerifyResetCodeScreen', 'VendorResetPasswordScreen'],
    base / 'features' / 'vendor_catalog' / 'models' / 'vendor_catalog_models.dart': ['VendorStats', 'VendorProductItem', 'VendorServiceItem'],
    base / 'features' / 'vendor_catalog' / 'services' / 'vendor_catalog_service.dart': ['vendorDashboardPath', 'vendorProductsPath', 'vendorServicesPath'],
    base / 'features' / 'vendor_catalog' / 'controllers' / 'vendor_catalog_controller.dart': ['VendorCatalogController', 'loadDashboard', 'createProduct', 'createService'],
    base / 'features' / 'vendor_catalog' / 'screens' / 'vendor_catalog_screens.dart': ['VendorDashboardScreen', 'VendorProductsScreen', 'VendorServicesScreen', 'VendorCatalogEditorScreen'],
    base / 'features' / 'vendor_operations' / 'vendor_operations.dart': ['VendorOperationsService', 'VendorOperationsController', 'VendorOperationsScreen'],
    base / 'features' / 'vendor_chatbot' / 'vendor_chatbot.dart': ['VendorChatbotService', 'VendorChatbotController', 'VendorChatbotScreen'],
    base / 'features' / 'vendor_account' / 'vendor_account.dart': ['VendorAccountService', 'VendorAccountController', 'VendorAccountScreen'],
    base / 'features' / 'vendor_reports' / 'vendor_reports.dart': ['VendorReportsService', 'VendorReportsController', 'VendorReportsScreen', 'VendorReportKpis'],
    base / 'features' / 'vendor_communication' / 'vendor_communication.dart': ['VendorCommunicationService', 'VendorCommunicationController', 'VendorCommunicationScreen', 'VendorChatThreadScreen'],
    base / 'features' / 'admin_auth' / 'services' / 'admin_auth_service.dart': ['adminLoginPath', 'adminMePath', 'adminLogoutPath'],
    base / 'features' / 'admin_auth' / 'screens' / 'admin_login_screen.dart': ['aurexsafe_admin_logo.png', 'AdminLoginScreen'],
    base / 'features' / 'admin_shell' / 'screens' / 'admin_shell_screen.dart': ['AdminShellScreen', 'تسجيل الخروج', 'إدارة التجار', 'ManageOrdersScreen', 'ManageServiceRequestsScreen', 'ManageNotificationsScreen', 'AdminReportsScreen', 'AdminSettingsScreen', 'RolesPermissionsScreen', 'AdminProfileScreen', 'ManagePaymentsScreen', 'ManageCommissionRulesScreen', 'ManageCommissionEntriesScreen', 'ManageWalletsScreen', 'ManageDisputesScreen', 'ManageCouponsScreen', 'ManageBannersScreen', 'AuditLogsScreen'],
    base / 'features' / 'admin_dashboard' / 'screens' / 'admin_dashboard_screen.dart': ['AdminDashboardScreen', 'الإجراءات المعلقة', 'أحدث الطلبات'],
    base / 'features' / 'admin_management' / 'screens' / 'admin_management_screens.dart': ['ManageUsersScreen', 'ManageVendorsScreen', 'إدارة المستخدمين', 'إدارة التجار'],
    base / 'features' / 'admin_catalog' / 'screens' / 'admin_catalog_screens.dart': ['ManageCategoriesScreen', 'ManageProductsScreen', 'ManageServicesScreen', 'إدارة التصنيفات'],
    base / 'features' / 'admin_orders' / 'models' / 'admin_order_models.dart': ['AdminOrder', 'AdminServiceRequest', 'AdminOrdersPage'],
    base / 'features' / 'admin_orders' / 'services' / 'admin_order_services.dart': ['adminOrdersPath', 'adminServiceRequestsPath', 'updateStatus'],
    base / 'features' / 'admin_orders' / 'controllers' / 'admin_order_controllers.dart': ['AdminOrdersController', 'AdminServiceRequestsController'],
    base / 'features' / 'admin_orders' / 'screens' / 'admin_order_screens.dart': ['ManageOrdersScreen', 'ManageServiceRequestsScreen', 'طلبات المنتجات', 'طلبات الخدمات'],
    base / 'features' / 'admin_support' / 'models' / 'admin_support_models.dart': ['AdminComplaint', 'AdminChatThread', 'AdminChatPage'],
    base / 'features' / 'admin_support' / 'services' / 'admin_support_services.dart': ['adminComplaintsPath', 'adminChatPath', 'updateStatus'],
    base / 'features' / 'admin_support' / 'controllers' / 'admin_support_controllers.dart': ['AdminComplaintsController', 'AdminChatController'],
    base / 'features' / 'admin_support' / 'screens' / 'admin_support_screens.dart': ['ManageComplaintsScreen', 'ManageChatScreen', 'إدارة الشكاوى', 'مراقبة المحادثات'],
    base / 'features' / 'admin_system' / 'models' / 'admin_system_models.dart': ['AdminNotificationItem', 'AdminReportData', 'AdminRoleItem'],
    base / 'features' / 'admin_system' / 'services' / 'admin_system_services.dart': ['adminNotificationsPath', 'adminReportsPath', 'adminSettingsPath', 'adminRolesPath'],
    base / 'features' / 'admin_system' / 'controllers' / 'admin_system_controllers.dart': ['AdminNotificationsController', 'AdminReportsController', 'AdminSettingsController', 'AdminRolesController', 'AdminProfileController'],
    base / 'features' / 'admin_system' / 'screens' / 'admin_system_screens.dart': ['ManageNotificationsScreen', 'AdminReportsScreen', 'AdminSettingsScreen', 'RolesPermissionsScreen', 'AdminProfileScreen'],
    base / 'features' / 'admin_finance' / 'models' / 'admin_finance_models.dart': ['AdminPaymentItem', 'AdminPaymentStats', 'AdminPaymentsPage'],
    base / 'features' / 'admin_finance' / 'services' / 'admin_finance_services.dart': ['adminPaymentsPath', 'adminCommissionRulesPath', 'adminCommissionEntriesPath', 'adminWalletsPath', 'adminDisputesPath'],
    base / 'features' / 'admin_finance' / 'controllers' / 'admin_finance_controllers.dart': ['AdminPaymentsController'],
    base / 'features' / 'admin_finance' / 'controllers' / 'admin_finance_extra_controllers.dart': ['AdminFinanceExtraController', 'loadRules', 'loadEntries', 'loadWallets', 'loadDisputes'],
    base / 'features' / 'admin_finance' / 'screens' / 'admin_finance_screens.dart': ['ManagePaymentsScreen', 'ManageCommissionRulesScreen', 'ManageCommissionEntriesScreen', 'ManageWalletsScreen', 'ManageDisputesScreen', 'المدفوعات'],
    base / 'features' / 'admin_content' / 'models' / 'admin_content_models.dart': ['AdminCouponItem', 'AdminBannerItem', 'AdminAuditItem'],
    base / 'features' / 'admin_content' / 'services' / 'admin_content_services.dart': ['adminCouponsPath', 'adminBannersPath', 'adminActivityLogsPath'],
    base / 'features' / 'admin_content' / 'controllers' / 'admin_content_controllers.dart': ['AdminCouponsController', 'AdminBannersController', 'AdminAuditLogsController'],
    base / 'features' / 'admin_content' / 'screens' / 'admin_content_screens.dart': ['ManageCouponsScreen', 'ManageBannersScreen', 'AuditLogsScreen', 'الكوبونات', 'البانرات', 'سجل التدقيق'],
    base / 'core' / 'constants' / 'app_constants.dart': ['adminLoginPath', 'adminMePath', 'adminChangePasswordPath', 'adminComplaintsPath', 'adminChatPath', 'adminNotificationsPath', 'adminReportsPath', 'adminSettingsPath', 'adminRolesPath', 'adminPaymentsPath', 'adminCommissionRulesPath', 'adminCommissionEntriesPath', 'adminWalletsPath', 'adminDisputesPath', 'adminCouponsPath', 'adminBannersPath', 'adminActivityLogsPath'],
}
for path, symbols in required.items():
    text = path.read_text(encoding='utf-8')
    for symbol in symbols:
        if symbol not in text: errors.append(f'{path}: missing symbol {symbol}')
if errors:
    print('\n'.join(errors)); raise SystemExit(1)
print(f'Flutter admin batch parse passed for {len(files)} Dart files.')
