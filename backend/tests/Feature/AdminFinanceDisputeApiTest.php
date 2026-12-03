<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\Category;
use App\Models\Complaint;
use App\Models\Role;
use App\Models\User;
use App\Models\Vendor;
use App\Models\VendorWallet;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class AdminFinanceDisputeApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_admin_can_manage_commission_rules_and_view_wallets(): void
    {
        $this->seed();
        $admin = User::query()->where('email', 'admin@aurexsafe.test')->firstOrFail();
        $vendor = Vendor::query()->firstOrFail();
        $token = $admin->createToken('finance-test')->plainTextToken;
        $headers = ['Authorization' => 'Bearer ' . $token];
        $this->withHeaders($headers)->postJson('/api/admin/commission-rules', ['name' => 'قاعدة عامة', 'scope_type' => 'global', 'product_rate' => 5, 'service_rate' => 7])->assertCreated()->assertJsonPath('data.product_rate', 5);
        $this->withHeaders($headers)->getJson('/api/admin/commission-rules')->assertOk()->assertJsonPath('data.0.name', 'قاعدة عامة');
        VendorWallet::create(['vendor_id' => $vendor->id, 'balance' => 120, 'pending_balance' => 30, 'lifetime_earnings' => 500, 'total_withdrawn' => 350, 'currency' => 'SAR', 'status' => 'active']);
        $this->withHeaders($headers)->getJson('/api/admin/wallets')->assertOk()->assertJsonPath('stats.balance', 120)->assertJsonPath('data.0.vendor.store_name', $vendor->store_name);
    }

    public function test_admin_can_open_dispute_from_complaint_and_follow_safe_transition(): void
    {
        $this->seed();
        $admin = User::query()->where('email', 'admin@aurexsafe.test')->firstOrFail();
        $customer = User::query()->where('email', 'customer@aurexsafe.test')->firstOrFail();
        $vendor = Vendor::query()->firstOrFail();
        $complaint = Complaint::create(['customer_id' => $customer->id, 'vendor_id' => $vendor->id, 'ticket_number' => 'CMP-TEST-001', 'complaint_type' => 'order', 'title' => 'نزاع تجريبي', 'description' => 'وصف النزاع', 'status' => 'under_review']);
        $token = $admin->createToken('dispute-test')->plainTextToken;
        $headers = ['Authorization' => 'Bearer ' . $token];
        $created = $this->withHeaders($headers)->postJson('/api/admin/disputes/from-complaint/' . $complaint->id, ['priority' => 'high'])->assertCreated()->assertJsonPath('data.priority', 'high');
        $caseId = $created->json('data.id');
        $this->withHeaders($headers)->putJson('/api/admin/disputes/' . $caseId . '/status', ['status' => 'under_review'])->assertOk()->assertJsonPath('data.status', 'under_review');
        $this->withHeaders($headers)->putJson('/api/admin/disputes/' . $caseId . '/status', ['status' => 'closed'])->assertStatus(422);
    }

    public function test_moderator_cannot_access_finance_or_disputes(): void
    {
        $this->seed();
        $moderator = User::factory()->create(['role' => 'admin', 'status' => 'active']);
        $moderator->adminRoles()->attach(Role::query()->where('slug', 'moderator')->firstOrFail());
        $token = $moderator->createToken('moderator-finance-test')->plainTextToken;
        $headers = ['Authorization' => 'Bearer ' . $token];
        $this->withHeaders($headers)->getJson('/api/admin/commission-rules')->assertForbidden();
        $this->withHeaders($headers)->getJson('/api/admin/wallets')->assertForbidden();
        $this->withHeaders($headers)->getJson('/api/admin/disputes')->assertForbidden();
    }
}
