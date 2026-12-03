<?php

declare(strict_types=1);

/**
 * Framework-free verification of the admin domain rules.
 *
 * Runs without Composer/Laravel (and therefore can run in CI containers that
 * only ship PHP): `php backend/scripts/verify_admin_domain.php`.
 *
 * It protects the invariants that are easy to break silently:
 *  - the permission registry matches every admin.permission:* used in routes,
 *  - the default role presets only reference real permissions,
 *  - maker/checker and settlement rules behave as documented,
 *  - the admin account guard refuses self-escalation and last-super-admin loss.
 */

require __DIR__ . '/../app/Support/AdminPermissionRegistry.php';
require __DIR__ . '/../app/Support/FinancialApprovalPolicy.php';
require __DIR__ . '/../app/Support/AdminAccountGuard.php';

use App\Support\AdminAccountGuard;
use App\Support\AdminPermissionRegistry;
use App\Support\FinancialApprovalPolicy;

$failures = [];
$assertions = 0;

function check(string $label, bool $condition, string $detail = ''): void
{
    global $failures, $assertions;
    $assertions++;
    if (!$condition) {
        $failures[] = $label . ($detail !== '' ? ' — ' . $detail : '');
    }
}

// ---------------------------------------------------------------- registry ---
$problems = AdminPermissionRegistry::validate();
check('registry.validate() returns no problems', $problems === [], implode('; ', $problems));

$slugs = AdminPermissionRegistry::slugs();
check('registry exposes permissions', count($slugs) >= 30, (string) count($slugs));
check('permission slugs are unique', count($slugs) === count(array_unique($slugs)));

$roles = AdminPermissionRegistry::roles();
$canonical = ['super-admin', 'system-administrator', 'finance-manager', 'finance-reviewer', 'operations-manager', 'support', 'vendor-moderator', 'catalog-manager', 'delivery-manager', 'marketing-manager', 'auditor', 'read-only'];
foreach ($canonical as $role) {
    check("default role '{$role}' exists", isset($roles[$role]));
}
check('at least 12 default roles', count($roles) >= 12, (string) count($roles));

check('super-admin is locked', AdminPermissionRegistry::isLockedRole('super-admin'));
check('finance-manager cannot approve refunds it creates', !in_array('approve-refunds', AdminPermissionRegistry::permissionsForRole('finance-manager'), true));
check('finance-reviewer can approve refunds', in_array('approve-refunds', AdminPermissionRegistry::permissionsForRole('finance-reviewer'), true));
check('finance-reviewer cannot create refunds', !in_array('manage-refunds', AdminPermissionRegistry::permissionsForRole('finance-reviewer'), true));
check('read-only has no mutating permission', array_diff(AdminPermissionRegistry::permissionsForRole('read-only'), ['view-dashboard', 'view-reports']) === []);
check('dangerous permissions flagged', count(AdminPermissionRegistry::dangerousSlugs()) >= 10);
check('manage-roles is dangerous', AdminPermissionRegistry::isDangerous('manage-roles'));

foreach (AdminPermissionRegistry::searchEntities() as $entity => $definition) {
    check("search entity '{$entity}' uses a real permission", AdminPermissionRegistry::exists($definition['permission']));
}

// Route contract.
$routes = (string) file_get_contents(__DIR__ . '/../routes/api.php');
preg_match_all('/admin\.permission:([a-z0-9\-,]+)/', $routes, $matches);
$routePermissions = [];
foreach ($matches[1] as $group) {
    foreach (explode(',', $group) as $slug) {
        if ($slug !== '') {
            $routePermissions[$slug] = true;
        }
    }
}
check('routes reference permissions', $routePermissions !== []);
$unknown = array_diff(array_keys($routePermissions), $slugs);
check('every route permission exists in registry', $unknown === [], implode(', ', $unknown));

// --------------------------------------------------------- finance policy ---
$decision = FinancialApprovalPolicy::evaluateDecision(7, 7, 'pending_approval', 'approved_pending_provider');
check('maker cannot approve own refund', $decision['allowed'] === false && $decision['code'] === FinancialApprovalPolicy::CODE_SEGREGATION);

$decision = FinancialApprovalPolicy::evaluateDecision(7, 9, 'pending_approval', 'approved_pending_provider');
check('independent checker can approve', $decision['allowed'] === true);

$decision = FinancialApprovalPolicy::evaluateDecision(7, 9, 'completed', 'approved_pending_provider');
check('decided request cannot be re-decided', $decision['allowed'] === false);

$decision = FinancialApprovalPolicy::evaluateDecision(7, 9, 'pending_approval', 'whatever');
check('unknown decision rejected', $decision['allowed'] === false);

$settle = FinancialApprovalPolicy::evaluateSettlement(7, 9, 'approved_pending_provider', 'BANK-REF-1', 10.0);
check('approved request is settleable by another admin', $settle['allowed'] === true);

$settle = FinancialApprovalPolicy::evaluateSettlement(7, 7, 'approved_pending_provider', 'BANK-REF-1', 10.0);
check('maker cannot settle own request', $settle['allowed'] === false && $settle['code'] === FinancialApprovalPolicy::CODE_SEGREGATION);

$settle = FinancialApprovalPolicy::evaluateSettlement(7, 9, 'pending_approval', 'BANK-REF-1', 10.0);
check('unapproved request is not settleable', $settle['allowed'] === false);

$settle = FinancialApprovalPolicy::evaluateSettlement(7, 9, 'approved_pending_provider', '   ', 10.0);
check('settlement requires provider reference', $settle['allowed'] === false && $settle['code'] === FinancialApprovalPolicy::CODE_REFERENCE);

$amount = FinancialApprovalPolicy::evaluateAmount(100.0, 100.0);
check('exact balance accepted', $amount['allowed'] === true);
$amount = FinancialApprovalPolicy::evaluateAmount(100.0, 100.01);
check('over-balance rejected', $amount['allowed'] === false);
$amount = FinancialApprovalPolicy::evaluateAmount(100.0, 0.0);
check('zero amount rejected', $amount['allowed'] === false);

check('legacy withdrawal status is still pending', FinancialApprovalPolicy::isPending('requested'));

// ---------------------------------------------------------- account guard ---
$knownRoles = array_keys($roles);
$guard = AdminAccountGuard::evaluateRoleChange(1, 1, ['admin'], ['admin'], $knownRoles, true, 2);
check('admin cannot change own roles', $guard['allowed'] === false && $guard['code'] === AdminAccountGuard::CODE_SELF);

$guard = AdminAccountGuard::evaluateRoleChange(1, 2, ['super-admin'], ['admin'], $knownRoles, false, 2);
check('non super-admin cannot grant super-admin', $guard['allowed'] === false);

$guard = AdminAccountGuard::evaluateRoleChange(1, 2, ['admin'], ['super-admin'], $knownRoles, true, 1);
check('last super-admin cannot be demoted', $guard['allowed'] === false && $guard['code'] === AdminAccountGuard::CODE_LAST_SUPER_ADMIN);

$guard = AdminAccountGuard::evaluateRoleChange(1, 2, ['admin'], ['super-admin'], $knownRoles, true, 2);
check('super-admin demotion allowed when another remains', $guard['allowed'] === true);

$guard = AdminAccountGuard::evaluateRoleChange(1, 2, ['ghost-role'], ['admin'], $knownRoles, true, 2);
check('unknown role rejected', $guard['allowed'] === false);

$guard = AdminAccountGuard::evaluateRoleChange(1, 2, [], ['admin'], $knownRoles, true, 2);
check('admin must keep at least one role', $guard['allowed'] === false);

$guard = AdminAccountGuard::evaluateStatusChange(1, 1, ['admin'], 2, 'suspended');
check('admin cannot suspend self', $guard['allowed'] === false);

$guard = AdminAccountGuard::evaluateStatusChange(1, 2, ['super-admin'], 1, 'suspended');
check('last super-admin cannot be suspended', $guard['allowed'] === false);

$guard = AdminAccountGuard::evaluateStatusChange(1, 2, ['admin'], 2, 'suspended');
check('regular admin can be suspended', $guard['allowed'] === true);

// ------------------------------------------------------------------ report ---
$total = $assertions;
$failed = count($failures);

echo $failed === 0
    ? "PASS {$total} assertions\n"
    : "FAIL {$failed}/{$total} assertions\n  - " . implode("\n  - ", $failures) . "\n";

exit($failed === 0 ? 0 : 1);
