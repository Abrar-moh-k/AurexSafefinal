<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\Order;
use App\Models\User;
use App\Models\Vendor;
use App\Models\VendorWallet;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class SecurityFinanceApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_vendor_withdrawal_is_idempotent_for_retries(): void
    {
        $vendorUser = User::factory()->create(['role' => 'vendor', 'status' => 'active']);
        $vendor = Vendor::create(['user_id' => $vendorUser->id, 'store_name' => 'Finance Store', 'status' => 'active']);
        VendorWallet::create([
            'vendor_id' => $vendor->id,
            'balance' => 200,
            'pending_balance' => 0,
            'lifetime_earnings' => 200,
            'total_withdrawn' => 0,
            'currency' => 'SAR',
            'status' => 'active',
        ]);

        $payload = ['amount' => 50, 'reason' => 'اختبار replay', 'idempotency_key' => 'vendor-withdrawal-test-001'];
        $first = $this->actingAs($vendorUser, 'sanctum')
            ->postJson('/api/vendor/wallet/withdrawals', $payload)
            ->assertCreated();
        $second = $this->actingAs($vendorUser, 'sanctum')
            ->postJson('/api/vendor/wallet/withdrawals', $payload)
            ->assertOk();

        $this->assertSame($first->json('data.id'), $second->json('data.id'));
        $this->assertDatabaseCount('withdrawal_requests', 1);
    }

    public function test_vendor_withdrawal_rejects_changed_replay_and_invalid_precision(): void
    {
        $vendorUser = User::factory()->create(['role' => 'vendor', 'status' => 'active']);
        $vendor = Vendor::create(['user_id' => $vendorUser->id, 'store_name' => 'Replay Finance Store', 'status' => 'active']);
        $wallet = VendorWallet::create(['vendor_id' => $vendor->id, 'balance' => 200, 'currency' => 'SAR', 'status' => 'active']);
        $api = $this->actingAs($vendorUser, 'sanctum');
        $payload = ['amount' => '50.00', 'reason' => 'test', 'idempotency_key' => 'vendor-withdrawal-conflict', 'expected_user_id' => $vendorUser->id];

        $api->postJson('/api/vendor/wallet/withdrawals', array_merge($payload, ['expected_user_id' => $vendorUser->id + 1]))->assertStatus(409);
        $this->assertDatabaseCount('withdrawal_requests', 0);
        $id = $api->postJson('/api/vendor/wallet/withdrawals', $payload)
            ->assertCreated()->assertJsonPath('data.status', 'requested')
            ->assertJsonPath('data.amount', 50)->assertJsonPath('data.requested_by', $vendorUser->id)->json('data.id');
        $api->getJson('/api/vendor/wallet')->assertOk()->assertJsonPath('data.balance', 200)
            ->assertJsonPath('data.reserved_withdrawals', 50)->assertJsonPath('data.available_balance', 150);
        $api->postJson('/api/vendor/wallet/withdrawals', array_merge($payload, ['amount' => '50.01']))->assertStatus(409);
        $api->postJson('/api/vendor/wallet/withdrawals', array_merge($payload, ['amount' => '50.0001', 'idempotency_key' => 'precision-test']))->assertUnprocessable();
        $api->postJson('/api/vendor/wallet/withdrawals', array_merge($payload, ['amount' => '10000000000', 'idempotency_key' => 'bounds-test']))->assertUnprocessable();
        $this->assertDatabaseCount('withdrawal_requests', 1);
        $this->assertDatabaseHas('withdrawal_requests', ['id' => $id, 'wallet_id' => $wallet->id, 'amount' => 50]);
        $this->assertDatabaseHas('activity_logs', ['subject_id' => $id, 'action' => 'withdrawal_requested']);
    }

    public function test_vendor_withdrawal_interoperates_with_admin_review_and_settlement(): void
    {
        $this->seed();
        $vendorUser = User::factory()->create(['role' => 'vendor', 'status' => 'active']);
        $vendor = Vendor::create(['user_id' => $vendorUser->id, 'store_name' => 'Reviewed Finance Store', 'status' => 'active']);
        $wallet = VendorWallet::create(['vendor_id' => $vendor->id, 'balance' => 200, 'currency' => 'SAR', 'status' => 'active']);
        $payload = ['amount' => 60, 'reason' => 'test', 'idempotency_key' => 'vendor-withdrawal-reviewed'];
        $id = $this->actingAs($vendorUser, 'sanctum')->postJson('/api/vendor/wallet/withdrawals', $payload)->assertCreated()->json('data.id');
        $admin = User::query()->where('email', 'admin@aurexsafe.test')->firstOrFail();
        $this->actingAs($admin, 'sanctum')->putJson("/api/admin/withdrawal-requests/{$id}/review", [
            'status' => 'approved_pending_provider', 'review_note' => 'independent review',
        ])->assertOk();
        $this->postJson("/api/admin/withdrawal-requests/{$id}/settle", ['provider_reference' => 'synthetic-reference'])->assertOk();
        $this->assertSame('140.00', $wallet->fresh()->balance);
        $this->assertDatabaseHas('withdrawal_requests', ['id' => $id, 'status' => 'completed']);
        $this->assertDatabaseHas('wallet_transactions', ['wallet_id' => $wallet->id, 'amount' => -60]);
        // Retrying a resolved request returns that same resolved request.
        $this->actingAs($vendorUser, 'sanctum')->postJson('/api/vendor/wallet/withdrawals', $payload)
            ->assertOk()->assertJsonPath('data.id', $id)->assertJsonPath('data.status', 'completed');
    }

    public function test_vendor_withdrawal_rejects_negative_amount(): void
    {
        $vendorUser = User::factory()->create(['role' => 'vendor', 'status' => 'active']);
        $vendor = Vendor::create(['user_id' => $vendorUser->id, 'store_name' => 'Negative Finance Store', 'status' => 'active']);
        VendorWallet::create(['vendor_id' => $vendor->id, 'balance' => 200, 'currency' => 'SAR', 'status' => 'active']);

        $this->actingAs($vendorUser, 'sanctum')
            ->postJson('/api/vendor/wallet/withdrawals', ['amount' => -10, 'reason' => 'negative', 'idempotency_key' => 'negative-withdrawal-test'])
            ->assertUnprocessable();
    }

    public function test_payment_idempotency_key_cannot_cross_orders(): void
    {
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $first = $this->order($customer, 'PAYMENT-ORDER-001');
        $second = $this->order($customer, 'PAYMENT-ORDER-002');
        $payload = ['provider' => 'cash_on_delivery', 'idempotency_key' => 'payment-key-cross-order'];

        $this->actingAs($customer, 'sanctum')
            ->postJson('/api/customer/orders/'.$first->id.'/payments/intent', $payload)
            ->assertOk();
        $this->actingAs($customer, 'sanctum')
            ->postJson('/api/customer/orders/'.$second->id.'/payments/intent', $payload)
            ->assertStatus(409);
    }

    private function order(User $customer, string $number): Order
    {
        return Order::create([
            'customer_id' => $customer->id,
            'order_number' => $number,
            'status' => 'pending',
            'payment_method' => 'cash_on_delivery',
            'payment_status' => 'pending',
            'subtotal' => 100,
            'shipping_fee' => 0,
            'tax' => 0,
            'discount' => 0,
            'total' => 100,
            'delivery_address' => ['city' => 'صنعاء'],
        ]);
    }
}
