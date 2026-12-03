<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\Delivery;
use App\Models\DeliveryDriver;
use App\Models\DeliveryEarning;
use App\Models\DeliveryPayout;
use App\Models\Order;
use App\Models\Role;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/** Payout ledger tests use synthetic money only, never live accounts. */
class DeliveryPayoutLedgerTest extends TestCase
{
    use RefreshDatabase;

    private function driver(): array
    {
        $user = User::factory()->create(['role' => 'delivery', 'status' => 'active']);
        $driver = DeliveryDriver::create(['user_id' => $user->id, 'status' => 'active', 'city' => 'Test', 'vehicle_type' => 'car', 'vehicle_number' => 'TEST', 'identity_data' => ['payout_method' => 'bank_transfer']]);
        return [$user, $driver];
    }

    private function earning(DeliveryDriver $driver, float $gross, ?float $net, string $method = 'card', string $paymentStatus = 'paid'): DeliveryEarning
    {
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $order = Order::create(['customer_id' => $customer->id, 'order_number' => 'PAYOUT-' . bin2hex(random_bytes(8)), 'status' => 'delivered', 'payment_method' => $method, 'payment_status' => $paymentStatus, 'subtotal' => 100, 'shipping_fee' => 0, 'tax' => 0, 'discount' => 0, 'total' => 100, 'delivery_address' => ['city' => 'Test']]);
        $delivery = Delivery::create(['order_id' => $order->id, 'delivery_driver_id' => $driver->id, 'status' => 'delivered', 'delivery_address' => ['city' => 'Test'], 'delivery_fee' => $gross]);
        return DeliveryEarning::create(['delivery_id' => $delivery->id, 'delivery_driver_id' => $driver->id, 'amount' => $gross, 'commission_amount' => $net === null ? 0 : $gross - $net, 'net_amount' => $net, 'status' => 'pending']);
    }

    private function admin(): User
    {
        $admin = User::factory()->create(['role' => 'admin', 'status' => 'active']);
        $role = Role::firstOrCreate(['slug' => 'super-admin'], ['name' => 'Super Admin', 'description' => 'Test']);
        $admin->adminRoles()->syncWithoutDetaching([$role->id]);
        return $admin;
    }

    public function test_partial_paid_and_rejected_payouts_allocate_net_earnings_without_reopening_money(): void
    {
        [$user, $driver] = $this->driver();
        $a = $this->earning($driver, 40, 36);
        $b = $this->earning($driver, 50, 45);
        Sanctum::actingAs($user);
        $this->getJson('/api/delivery/earnings/summary')->assertOk()->assertJsonPath('data.available_balance', 81);
        $first = $this->postJson('/api/delivery/payouts', ['amount' => 30, 'idempotency_key' => 'one'])->assertCreated();
        $this->getJson('/api/delivery/earnings/summary')->assertJsonPath('data.available_balance', 51);
        Sanctum::actingAs($this->admin());
        $this->putJson('/api/admin/delivery/payouts/' . $first->json('data.id'), ['status' => 'paid'])->assertOk();
        $this->assertSame('pending', $a->fresh()->status);
        Sanctum::actingAs($user);
        $this->getJson('/api/delivery/earnings/summary')->assertJsonPath('data.available_balance', 51);
        $second = $this->postJson('/api/delivery/payouts', ['amount' => 40, 'idempotency_key' => 'two'])->assertCreated();
        $this->assertDatabaseHas('delivery_payout_allocations', ['delivery_payout_id' => $second->json('data.id'), 'delivery_earning_id' => $a->id, 'amount' => 6]);
        $this->assertDatabaseHas('delivery_payout_allocations', ['delivery_payout_id' => $second->json('data.id'), 'delivery_earning_id' => $b->id, 'amount' => 34]);
        Sanctum::actingAs($this->admin());
        $this->putJson('/api/admin/delivery/payouts/' . $second->json('data.id'), ['status' => 'rejected', 'failure_reason' => 'Synthetic rejection'])->assertOk();
        Sanctum::actingAs($user);
        $this->getJson('/api/delivery/earnings/summary')->assertJsonPath('data.available_balance', 51);
        $third = $this->postJson('/api/delivery/payouts', ['amount' => 40, 'idempotency_key' => 'three'])->assertCreated();
        Sanctum::actingAs($this->admin());
        $this->putJson('/api/admin/delivery/payouts/' . $third->json('data.id'), ['status' => 'paid'])->assertOk();
        $this->assertSame('paid', $a->fresh()->status);
        $this->assertSame('pending', $b->fresh()->status);
        Sanctum::actingAs($user);
        $this->getJson('/api/delivery/earnings/summary')->assertJsonPath('data.available_balance', 11);
        $this->postJson('/api/delivery/payouts', ['amount' => 20, 'idempotency_key' => 'four'])->assertStatus(422);
    }

    public function test_cod_and_unpaid_orders_are_held_and_not_misreported_as_cash_collected(): void
    {
        [$user, $driver] = $this->driver();
        $cod = $this->earning($driver, 40, 36, 'cash_on_delivery', 'paid');
        $unpaid = $this->earning($driver, 20, 18, 'bank_transfer', 'pending');
        $card = $this->earning($driver, 50, 45, 'card', 'paid');
        Sanctum::actingAs($user);
        $this->getJson('/api/delivery/earnings/summary')->assertOk()
            ->assertJsonPath('data.available_balance', 45)
            ->assertJsonPath('data.cod_earnings_held', 36)
            ->assertJsonPath('data.pending_payment_earnings', 18)
            ->assertJsonPath('data.cash_collected', null);
        $payout = $this->postJson('/api/delivery/payouts', ['amount' => 45, 'idempotency_key' => 'non-cod'])->assertCreated();
        $this->assertDatabaseHas('delivery_payout_allocations', ['delivery_payout_id' => $payout->json('data.id'), 'delivery_earning_id' => $card->id, 'amount' => 45]);
        $this->assertDatabaseMissing('delivery_payout_allocations', ['delivery_payout_id' => $payout->json('data.id'), 'delivery_earning_id' => $cod->id]);
        $this->assertDatabaseMissing('delivery_payout_allocations', ['delivery_payout_id' => $payout->json('data.id'), 'delivery_earning_id' => $unpaid->id]);
        $this->postJson('/api/delivery/payouts', ['amount' => '20.001', 'idempotency_key' => 'invalid-decimal'])->assertStatus(422);
    }

    public function test_failed_allocation_rolls_back_the_entire_payout(): void
    {
        [, $driver] = $this->driver();
        $this->earning($driver, 100, 90);
        \App\Models\DeliveryPayoutAllocation::creating(static function (): void { throw new \RuntimeException('synthetic allocation failure'); });
        try {
            app(\App\Services\Delivery\DeliveryPayoutService::class)->requestPayout($driver, 30, 'bank_transfer', 'rollback-test');
            $this->fail('Expected injected allocation failure');
        } catch (\RuntimeException $e) {
            $this->assertSame('synthetic allocation failure', $e->getMessage());
        } finally {
            \App\Models\DeliveryPayoutAllocation::flushEventListeners();
        }
        $this->assertDatabaseCount('delivery_payouts', 0);
        $this->assertDatabaseCount('delivery_payout_allocations', 0);
        $payout = app(\App\Services\Delivery\DeliveryPayoutService::class)->requestPayout($driver, 30, 'bank_transfer', 'rollback-test');
        $this->assertDatabaseHas('delivery_payout_allocations', ['delivery_payout_id' => $payout->id, 'amount' => 30]);
    }

    public function test_legacy_null_or_inconsistent_net_is_frozen_for_review(): void
    {
        [$user, $driver] = $this->driver();
        $legacy = $this->earning($driver, 40, null);
        Sanctum::actingAs($user);
        $this->getJson('/api/delivery/earnings/summary')->assertOk()->assertJsonPath('data.reconciliation_required', true);
        $this->postJson('/api/delivery/payouts', ['amount' => 20, 'idempotency_key' => 'held-legacy'])->assertStatus(422);
        $legacy->update(['net_amount' => 36, 'commission_amount' => 0]); // contradicts recorded components
        $this->getJson('/api/delivery/earnings/summary')->assertJsonPath('data.reconciliation_required', true)->assertJsonPath('data.available_balance', 0);
        $this->postJson('/api/delivery/payouts', ['amount' => 20, 'idempotency_key' => 'held-legacy'])->assertStatus(422);
        $this->assertDatabaseCount('delivery_payouts', 0);
    }

    public function test_legacy_payouts_without_allocations_are_frozen_for_review(): void
    {
        [$user, $driver] = $this->driver();
        $this->earning($driver, 100, 90);
        $legacy = DeliveryPayout::create(['delivery_driver_id' => $driver->id, 'amount' => 30, 'fee' => 0.3, 'net_amount' => 29.7, 'payment_method' => 'bank_transfer', 'reference' => 'LEGACY-TEST', 'status' => 'pending', 'requested_at' => now()]);
        Sanctum::actingAs($user);
        $this->getJson('/api/delivery/earnings/summary')->assertOk()->assertJsonPath('data.reconciliation_required', true)->assertJsonPath('data.available_balance', 0);
        $this->postJson('/api/delivery/payouts', ['amount' => 30, 'idempotency_key' => 'held-legacy-payout'])->assertStatus(422);
        Sanctum::actingAs($this->admin());
        $this->putJson('/api/admin/delivery/payouts/' . $legacy->id, ['status' => 'paid'])->assertStatus(422);
        $this->assertSame('pending', $legacy->fresh()->status);
        $this->assertDatabaseCount('delivery_payouts', 1);
    }
}
