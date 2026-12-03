<?php

declare(strict_types=1);

namespace Tests\Unit;

use App\Support\AdminAccountGuard;
use App\Support\AdminPermissionRegistry;
use App\Support\FinancialApprovalPolicy;
use PHPUnit\Framework\TestCase;

/**
 * Pure domain rules (no database, no container).
 *
 * Mirrors backend/scripts/verify_admin_domain.php so the same invariants are
 * checked both in the PHPUnit suite and in a framework-free CI step.
 */
class AdminDomainRulesTest extends TestCase
{
    public function test_registry_is_internally_consistent_and_matches_routes(): void
    {
        $this->assertSame([], AdminPermissionRegistry::validate());
        $this->assertGreaterThanOrEqual(30, count(AdminPermissionRegistry::slugs()));
        $this->assertGreaterThanOrEqual(12, count(AdminPermissionRegistry::roles()));
    }

    public function test_finance_presets_keep_maker_and_checker_apart(): void
    {
        $manager = AdminPermissionRegistry::permissionsForRole('finance-manager');
        $reviewer = AdminPermissionRegistry::permissionsForRole('finance-reviewer');

        $this->assertContains('manage-refunds', $manager);
        $this->assertNotContains('approve-refunds', $manager, 'The maker must not be able to approve.');
        $this->assertContains('approve-refunds', $reviewer);
        $this->assertNotContains('manage-refunds', $reviewer, 'The checker must not be able to create.');
    }

    public function test_maker_cannot_approve_own_request(): void
    {
        $result = FinancialApprovalPolicy::evaluateDecision(10, 10, 'pending_approval', 'approved_pending_provider');

        $this->assertFalse($result['allowed']);
        $this->assertSame(FinancialApprovalPolicy::CODE_SEGREGATION, $result['code']);
    }

    public function test_independent_checker_can_approve_once(): void
    {
        $this->assertTrue(FinancialApprovalPolicy::evaluateDecision(10, 11, 'pending_approval', 'approved_pending_provider')['allowed']);
        $this->assertFalse(FinancialApprovalPolicy::evaluateDecision(10, 11, 'approved_pending_provider', 'rejected')['allowed']);
    }

    public function test_settlement_requires_approval_reference_and_a_different_actor(): void
    {
        $this->assertFalse(FinancialApprovalPolicy::evaluateSettlement(10, 10, 'approved_pending_provider', 'REF', 5)['allowed']);
        $this->assertFalse(FinancialApprovalPolicy::evaluateSettlement(10, 11, 'pending_approval', 'REF', 5)['allowed']);
        $this->assertFalse(FinancialApprovalPolicy::evaluateSettlement(10, 11, 'approved_pending_provider', '', 5)['allowed']);
        $this->assertTrue(FinancialApprovalPolicy::evaluateSettlement(10, 11, 'approved_pending_provider', 'REF', 5)['allowed']);
    }

    public function test_amount_must_not_exceed_available_balance(): void
    {
        $this->assertTrue(FinancialApprovalPolicy::evaluateAmount(100, 100)['allowed']);
        $this->assertFalse(FinancialApprovalPolicy::evaluateAmount(100, 100.01)['allowed']);
        $this->assertFalse(FinancialApprovalPolicy::evaluateAmount(0, 1)['allowed']);
    }

    public function test_admin_cannot_change_own_roles(): void
    {
        $result = AdminAccountGuard::evaluateRoleChange(
            5,
            5,
            ['super-admin'],
            ['support'],
            array_keys(AdminPermissionRegistry::roles()),
            false,
            1,
        );

        $this->assertFalse($result['allowed']);
        $this->assertSame(AdminAccountGuard::CODE_SELF, $result['code']);
    }

    public function test_last_super_admin_cannot_be_demoted(): void
    {
        $result = AdminAccountGuard::evaluateRoleChange(
            5,
            6,
            ['admin'],
            ['super-admin'],
            array_keys(AdminPermissionRegistry::roles()),
            true,
            1,
        );

        $this->assertFalse($result['allowed']);
        $this->assertSame(AdminAccountGuard::CODE_LAST_SUPER_ADMIN, $result['code']);
    }

    public function test_only_super_admin_may_grant_super_admin(): void
    {
        $result = AdminAccountGuard::evaluateRoleChange(
            5,
            6,
            ['super-admin'],
            ['admin'],
            array_keys(AdminPermissionRegistry::roles()),
            false,
            3,
        );

        $this->assertFalse($result['allowed']);
        $this->assertSame(AdminAccountGuard::CODE_FORBIDDEN, $result['code']);
    }
}
