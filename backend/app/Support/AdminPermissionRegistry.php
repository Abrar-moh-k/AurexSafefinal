<?php

declare(strict_types=1);

namespace App\Support;

/**
 * Canonical RBAC registry for the AurexSafe admin workspace.
 *
 * This class is the single source of truth for:
 *  - every admin permission slug (used by routes via admin.permission:*),
 *  - the module each permission belongs to (used by the permission matrix UI),
 *  - the default role presets (used by the seeder and by "reset to defaults"),
 *  - which permissions are financially/security sensitive (used by the UI to warn
 *    before granting them and by the backend to demand confirmations).
 *
 * It deliberately has **no Laravel dependency** so it can be unit tested in
 * isolation (see scripts/verify_admin_domain.php and tests/Unit/AdminPermissionRegistryTest.php).
 *
 * When adding a permission: add it here, protect the route with it, and the
 * seeder + Flutter navigation will pick it up. Never invent a slug inline in a
 * controller or a widget.
 */
final class AdminPermissionRegistry
{
    /** Permission slugs that touch money, identity or platform-wide configuration. */
    private const DANGEROUS = [
        'manage-payments',
        'verify-payments',
        'manage-refunds',
        'approve-refunds',
        'manage-withdrawals',
        'approve-withdrawals',
        'manage-commissions',
        'manage-wallets',
        'manage-delivery-payouts',
        'manage-roles',
        'manage-admin-users',
        'manage-settings',
        'manage-disputes',
        'view-audit-logs',
        'export-reports',
        'approve-vendors',
        'manage-delivery-documents',
    ];

    /**
     * module => [ slug => [label (ar), action] ]
     *
     * @return array<string, array<string, array{label: string, action: string}>>
     */
    public static function modules(): array
    {
        return [
            'dashboard' => [
                'view-dashboard' => ['label' => 'عرض لوحة القيادة التنفيذية', 'action' => 'view'],
            ],
            'users' => [
                'manage-users' => ['label' => 'إدارة حسابات العملاء', 'action' => 'manage'],
                'suspend-users' => ['label' => 'تعليق وإعادة تفعيل حسابات العملاء', 'action' => 'suspend'],
            ],
            'vendors' => [
                'manage-vendors' => ['label' => 'إدارة ملفات التجار', 'action' => 'manage'],
                'approve-vendors' => ['label' => 'اعتماد ورفض التجار والوثائق', 'action' => 'approve'],
                'suspend-vendors' => ['label' => 'تعليق وإعادة تفعيل التجار', 'action' => 'suspend'],
            ],
            'categories' => [
                'manage-categories' => ['label' => 'إدارة تصنيفات السوق', 'action' => 'manage'],
            ],
            'products' => [
                'manage-products' => ['label' => 'إدارة المنتجات', 'action' => 'manage'],
                'approve-products' => ['label' => 'اعتماد ورفض المنتجات', 'action' => 'approve'],
            ],
            'services' => [
                'manage-services' => ['label' => 'إدارة الخدمات', 'action' => 'manage'],
                'approve-services' => ['label' => 'اعتماد ورفض الخدمات', 'action' => 'approve'],
            ],
            'orders' => [
                'manage-orders' => ['label' => 'إدارة الطلبات وتغيير حالاتها', 'action' => 'manage'],
            ],
            'service_requests' => [
                'manage-service-requests' => ['label' => 'إدارة طلبات الخدمات', 'action' => 'manage'],
            ],
            'delivery' => [
                'manage-delivery-ops' => ['label' => 'إدارة عمليات التوصيل والمناوبات والبلاغات', 'action' => 'manage'],
                'manage-delivery-documents' => ['label' => 'مراجعة وثائق المندوبين والوصول إليها', 'action' => 'approve'],
                'manage-delivery-support' => ['label' => 'إدارة تذاكر دعم المندوبين', 'action' => 'manage'],
                'assign-deliveries' => ['label' => 'إسناد الشحنات للمندوبين', 'action' => 'assign'],
                'manage-delivery-payouts' => ['label' => 'اعتماد تحويلات أرباح المندوبين', 'action' => 'approve'],
            ],
            'payments' => [
                'view-payments' => ['label' => 'عرض المدفوعات والإيصالات', 'action' => 'view'],
                'manage-payments' => ['label' => 'توثيق ورفض المدفوعات', 'action' => 'approve'],
                'verify-payments' => ['label' => 'التحقق من التحويلات البنكية', 'action' => 'approve'],
            ],
            'commissions' => [
                'view-commissions' => ['label' => 'عرض قيود العمولات', 'action' => 'view'],
                'manage-commissions' => ['label' => 'إدارة قواعد العمولات', 'action' => 'manage'],
            ],
            'wallets' => [
                'view-wallets' => ['label' => 'عرض محافظ التجار وحركاتها', 'action' => 'view'],
                'manage-wallets' => ['label' => 'تسويات المحافظ والقيود العكسية', 'action' => 'manage'],
            ],
            'finance' => [
                'manage-refunds' => ['label' => 'إنشاء طلبات الاسترداد (Maker)', 'action' => 'create'],
                'approve-refunds' => ['label' => 'مراجعة واعتماد الاستردادات (Checker)', 'action' => 'approve'],
                'manage-withdrawals' => ['label' => 'إنشاء طلبات السحب (Maker)', 'action' => 'create'],
                'approve-withdrawals' => ['label' => 'مراجعة واعتماد السحوبات (Checker)', 'action' => 'approve'],
            ],
            'complaints' => [
                'manage-complaints' => ['label' => 'إدارة الشكاوى والردود', 'action' => 'manage'],
            ],
            'disputes' => [
                'manage-disputes' => ['label' => 'إدارة النزاعات المالية وقراراتها', 'action' => 'manage'],
            ],
            'content' => [
                'manage-content' => ['label' => 'إدارة محتوى الواجهة', 'action' => 'manage'],
                'manage-banners' => ['label' => 'إدارة البانرات', 'action' => 'manage'],
                'manage-coupons' => ['label' => 'إدارة الكوبونات', 'action' => 'manage'],
            ],
            'notifications' => [
                'manage-notifications' => ['label' => 'استلام وإدارة الإشعارات الإدارية', 'action' => 'manage'],
            ],
            'reports' => [
                'view-reports' => ['label' => 'عرض التقارير والتحليلات', 'action' => 'view'],
                'export-reports' => ['label' => 'تصدير التقارير', 'action' => 'export'],
            ],
            'audit' => [
                'view-audit-logs' => ['label' => 'عرض سجل التدقيق', 'action' => 'view'],
            ],
            'system' => [
                'manage-roles' => ['label' => 'إدارة الأدوار والصلاحيات', 'action' => 'manage'],
                'manage-admin-users' => ['label' => 'إدارة حسابات فريق الإدارة وجلساته', 'action' => 'manage'],
                'manage-settings' => ['label' => 'إدارة إعدادات المنصة', 'action' => 'manage'],
                'view-platform-health' => ['label' => 'مراقبة صحة المنصة', 'action' => 'view'],
            ],
            'ai' => [
                'use-admin-chatbot' => ['label' => 'استخدام المساعد الذكي الإداري', 'action' => 'use'],
            ],
        ];
    }

    /**
     * Default roles. "locked" roles cannot have their permission set edited and
     * can never be left without an active holder.
     *
     * @return array<string, array{name: string, name_ar: string, description: string, permissions: array<int, string>|string, locked?: bool}>
     */
    public static function roles(): array
    {
        return [
            'super-admin' => [
                'name' => 'Super Admin',
                'name_ar' => 'مدير أعلى',
                'description' => 'صلاحيات كاملة غير قابلة للتعديل. يجب أن يبقى حساب واحد نشط على الأقل.',
                'permissions' => '*',
                'locked' => true,
            ],
            'system-administrator' => [
                'name' => 'System Administrator',
                'name_ar' => 'مدير النظام',
                'description' => 'إدارة المستخدمين الإداريين والإعدادات والتقارير دون تنفيذ عمليات مالية.',
                'permissions' => [
                    'view-dashboard', 'manage-users', 'manage-admin-users', 'manage-settings',
                    'manage-roles', 'view-reports', 'export-reports', 'view-audit-logs',
                    'view-platform-health', 'manage-notifications', 'use-admin-chatbot',
                ],
            ],
            'admin' => [
                'name' => 'Admin',
                'name_ar' => 'مدير',
                'description' => 'إدارة العمليات اليومية للمنصة.',
                'permissions' => [
                    'view-dashboard', 'manage-users', 'suspend-users', 'manage-vendors',
                    'approve-vendors', 'suspend-vendors', 'manage-categories', 'manage-products',
                    'approve-products', 'manage-services', 'approve-services', 'manage-orders',
                    'manage-service-requests', 'manage-complaints', 'manage-notifications',
                    'view-reports', 'export-reports', 'view-payments', 'manage-payments',
                    'view-commissions', 'manage-commissions', 'view-wallets', 'manage-disputes',
                    'manage-delivery-ops', 'manage-delivery-documents', 'manage-delivery-support', 'assign-deliveries', 'use-admin-chatbot',
                ],
            ],
            'operations-manager' => [
                'name' => 'Operations Manager',
                'name_ar' => 'مدير العمليات',
                'description' => 'متابعة الطلبات والتوصيل والشكاوى اليومية.',
                'permissions' => [
                    'view-dashboard', 'manage-orders', 'manage-service-requests',
                    'manage-delivery-ops', 'manage-delivery-support', 'assign-deliveries', 'manage-complaints',
                    'manage-notifications', 'view-reports', 'use-admin-chatbot',
                ],
            ],
            'finance-manager' => [
                'name' => 'Finance Manager',
                'name_ar' => 'مدير مالي',
                'description' => 'متابعة المدفوعات والعمولات والمحافظ والتقارير المالية.',
                'permissions' => [
                    'view-dashboard', 'view-payments', 'verify-payments', 'manage-refunds',
                    'manage-withdrawals', 'view-commissions', 'manage-commissions',
                    'view-wallets', 'manage-wallets', 'view-reports', 'export-reports',
                    'manage-delivery-payouts', 'use-admin-chatbot',
                ],
            ],
            'finance-reviewer' => [
                'name' => 'Finance Reviewer',
                'name_ar' => 'مراجع مالي',
                'description' => 'اعتماد الاستردادات والسحوبات فقط (Checker) دون إنشائها.',
                'permissions' => [
                    'view-dashboard', 'view-payments', 'approve-refunds',
                    'approve-withdrawals', 'view-wallets', 'view-commissions', 'view-reports',
                ],
            ],
            /* Legacy alias kept so existing installations keep working. */
            'finance' => [
                'name' => 'Finance',
                'name_ar' => 'مالية',
                'description' => 'دور مالي قديم (توافق خلفي) — يوصى باستخدام Finance Manager/Reviewer.',
                'permissions' => [
                    'view-dashboard', 'view-payments', 'manage-payments', 'view-commissions',
                    'manage-commissions', 'view-wallets', 'view-reports', 'export-reports',
                    'manage-refunds', 'approve-refunds', 'manage-withdrawals',
                    'approve-withdrawals', 'manage-delivery-payouts',
                ],
            ],
            'vendor-moderator' => [
                'name' => 'Vendor Moderator',
                'name_ar' => 'مراجع التجار',
                'description' => 'مراجعة ملفات التجار والوثائق واعتمادها أو رفضها.',
                'permissions' => [
                    'view-dashboard', 'manage-vendors', 'approve-vendors', 'suspend-vendors',
                    'view-reports',
                ],
            ],
            /* Legacy alias. */
            'moderator' => [
                'name' => 'Moderator',
                'name_ar' => 'مشرف محتوى (قديم)',
                'description' => 'اعتماد المحتوى والتجار (توافق خلفي).',
                'permissions' => [
                    'view-dashboard', 'approve-vendors', 'manage-categories',
                    'approve-products', 'approve-services', 'view-reports',
                ],
            ],
            'catalog-manager' => [
                'name' => 'Catalog Manager',
                'name_ar' => 'مدير الكتالوج',
                'description' => 'إدارة التصنيفات والمنتجات والخدمات ومراجعتها.',
                'permissions' => [
                    'view-dashboard', 'manage-categories', 'manage-products',
                    'approve-products', 'manage-services', 'approve-services', 'view-reports',
                ],
            ],
            'delivery-manager' => [
                'name' => 'Delivery Manager',
                'name_ar' => 'مدير التوصيل',
                'description' => 'إدارة المندوبين وإسناد الشحنات وعمليات التوصيل.',
                'permissions' => [
                    'view-dashboard', 'manage-orders', 'manage-delivery-ops',
                    'manage-delivery-documents', 'manage-delivery-support', 'assign-deliveries', 'manage-delivery-payouts', 'view-reports',
                ],
            ],
            'support' => [
                'name' => 'Customer Support',
                'name_ar' => 'دعم العملاء',
                'description' => 'التعامل مع العملاء والشكاوى والمحادثات.',
                'permissions' => [
                    'view-dashboard', 'manage-users', 'manage-orders',
                    'manage-service-requests', 'manage-complaints', 'manage-notifications',
                    'manage-delivery-support', 'use-admin-chatbot',
                ],
            ],
            'marketing-manager' => [
                'name' => 'Marketing Manager',
                'name_ar' => 'مدير التسويق',
                'description' => 'إدارة الكوبونات والبانرات والمحتوى الترويجي.',
                'permissions' => [
                    'view-dashboard', 'manage-content', 'manage-banners', 'manage-coupons',
                    'view-reports',
                ],
            ],
            /* Legacy alias. */
            'content-manager' => [
                'name' => 'Content Manager',
                'name_ar' => 'مدير المحتوى (قديم)',
                'description' => 'إدارة محتوى السوق والعروض (توافق خلفي).',
                'permissions' => [
                    'view-dashboard', 'manage-categories', 'manage-products',
                    'approve-products', 'manage-services', 'approve-services',
                    'manage-content', 'manage-banners', 'manage-coupons',
                ],
            ],
            'auditor' => [
                'name' => 'Auditor',
                'name_ar' => 'مدقق',
                'description' => 'قراءة سجل التدقيق والتقارير دون أي تعديل.',
                'permissions' => [
                    'view-dashboard', 'view-reports', 'export-reports', 'view-audit-logs',
                    'view-payments', 'view-commissions', 'view-wallets',
                ],
            ],
            /* Legacy alias. */
            'audit-viewer' => [
                'name' => 'Audit Viewer',
                'name_ar' => 'مشاهد التدقيق (قديم)',
                'description' => 'قراءة سجل التدقيق (توافق خلفي).',
                'permissions' => ['view-dashboard', 'view-reports', 'view-audit-logs'],
            ],
            'read-only' => [
                'name' => 'Read Only',
                'name_ar' => 'قراءة فقط',
                'description' => 'اطلاع عام على لوحة القيادة والتقارير دون أي إجراء.',
                'permissions' => ['view-dashboard', 'view-reports'],
            ],
        ];
    }

    /**
     * Entities exposed by the global search bar and the permission that guards them.
     *
     * @return array<string, array{label: string, permission: string}>
     */
    public static function searchEntities(): array
    {
        return [
            'users' => ['label' => 'العملاء', 'permission' => 'manage-users'],
            'vendors' => ['label' => 'التجار', 'permission' => 'manage-vendors'],
            'orders' => ['label' => 'الطلبات', 'permission' => 'manage-orders'],
            'service_requests' => ['label' => 'طلبات الخدمات', 'permission' => 'manage-service-requests'],
            'products' => ['label' => 'المنتجات', 'permission' => 'manage-products'],
            'services' => ['label' => 'الخدمات', 'permission' => 'manage-services'],
            'payments' => ['label' => 'المدفوعات', 'permission' => 'view-payments'],
            'deliveries' => ['label' => 'الشحنات', 'permission' => 'manage-orders'],
            'complaints' => ['label' => 'الشكاوى', 'permission' => 'manage-complaints'],
            'disputes' => ['label' => 'النزاعات', 'permission' => 'manage-disputes'],
        ];
    }

    /**
     * Flat list of every permission definition (seeder + matrix friendly).
     *
     * @return array<int, array{slug: string, name: string, module: string, action: string, dangerous: bool}>
     */
    public static function all(): array
    {
        $rows = [];
        foreach (self::modules() as $module => $permissions) {
            foreach ($permissions as $slug => $definition) {
                $rows[] = [
                    'slug' => $slug,
                    'name' => $definition['label'],
                    'module' => $module,
                    'action' => $definition['action'],
                    'dangerous' => in_array($slug, self::DANGEROUS, true),
                ];
            }
        }

        return $rows;
    }

    /** @return array<int, string> */
    public static function slugs(): array
    {
        return array_map(static fn (array $row): string => $row['slug'], self::all());
    }

    /** @return array<int, string> */
    public static function dangerousSlugs(): array
    {
        return array_values(array_filter(self::slugs(), [self::class, 'isDangerous']));
    }

    public static function isDangerous(string $slug): bool
    {
        return in_array($slug, self::DANGEROUS, true);
    }

    public static function exists(string $slug): bool
    {
        return in_array($slug, self::slugs(), true);
    }

    public static function moduleOf(string $slug): ?string
    {
        foreach (self::modules() as $module => $permissions) {
            if (array_key_exists($slug, $permissions)) {
                return $module;
            }
        }

        return null;
    }

    /** @return array<int, string> */
    public static function permissionsForRole(string $roleSlug): array
    {
        $role = self::roles()[$roleSlug] ?? null;
        if ($role === null) {
            return [];
        }

        return $role['permissions'] === '*' ? self::slugs() : array_values($role['permissions']);
    }

    public static function isLockedRole(string $roleSlug): bool
    {
        return (bool) (self::roles()[$roleSlug]['locked'] ?? false);
    }

    /**
     * Structural self-check used by tests and by `settings` screens that let an
     * operator reset roles to defaults: every preset must only reference known
     * permissions, and every permission must belong to exactly one module.
     *
     * @return array<int, string> list of problems (empty when healthy)
     */
    public static function validate(): array
    {
        $problems = [];
        $known = self::slugs();

        if (count($known) !== count(array_unique($known))) {
            $problems[] = 'duplicate permission slug detected';
        }

        foreach (self::roles() as $slug => $role) {
            if ($role['permissions'] === '*') {
                continue;
            }
            foreach ($role['permissions'] as $permission) {
                if (!in_array($permission, $known, true)) {
                    $problems[] = "role {$slug} references unknown permission {$permission}";
                }
            }
        }

        foreach (self::searchEntities() as $entity => $definition) {
            if (!in_array($definition['permission'], $known, true)) {
                $problems[] = "search entity {$entity} references unknown permission {$definition['permission']}";
            }
        }

        // Route contract: every slug used by routes/api.php must exist here.
        $routesFile = dirname(__DIR__, 2) . '/routes/api.php';
        if (is_file($routesFile)) {
            $contents = (string) file_get_contents($routesFile);
            if (preg_match_all('/admin\.permission:([a-z0-9\-,]+)/', $contents, $matches) > 0) {
                foreach ($matches[1] as $group) {
                    foreach (explode(',', $group) as $slug) {
                        if ($slug !== '' && !in_array($slug, $known, true)) {
                            $problems[] = "route references unknown permission {$slug}";
                        }
                    }
                }
            }
        }

        return array_values(array_unique($problems));
    }
}
