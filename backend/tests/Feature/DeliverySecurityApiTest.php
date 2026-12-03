<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\Role as AdminRole;
use App\Models\Delivery;
use App\Models\DeliveryDocument;
use App\Models\DeliveryDriver;
use App\Models\DeliveryEarning;
use App\Models\DeliveryPayout;
use App\Models\Order;
use App\Models\User;
use App\Models\Vendor;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/**
 * Security contract for the delivery module.
 *
 * These tests are the acceptance criteria for the hardening work: OTP
 * brute-force protection, driver scoping, location tampering, document-gated
 * shifts, idempotent payouts and password reset.
 */
class DeliverySecurityApiTest extends TestCase
{
    use RefreshDatabase;

    private function driver(array $driverAttributes = [], array $userAttributes = []): array
    {
        $user = User::factory()->create(array_merge([
            'role' => 'delivery',
            'status' => 'active',
        ], $userAttributes));

        $driver = DeliveryDriver::create(array_merge([
            'user_id' => $user->id,
            'city' => 'صنعاء',
            'vehicle_type' => 'motorcycle',
            'vehicle_number' => 'ABC-123',
            'status' => 'active',
            'is_available' => false,
        ], $driverAttributes));

        return [$user, $driver];
    }

    private function superAdmin(): User
    {
        $admin = User::factory()->create(['role' => 'admin', 'status' => 'active']);
        $role = AdminRole::query()->firstOrCreate(
            ['slug' => 'super-admin'],
            ['name' => 'Super Admin', 'description' => 'Full platform access'],
        );
        $admin->adminRoles()->syncWithoutDetaching([$role->id]);

        return $admin;
    }

    private function orderFor(User $customer, array $overrides = []): Order
    {
        return Order::create(array_merge([
            'customer_id' => $customer->id,
            'order_number' => 'ORD-' . strtoupper(bin2hex(random_bytes(3))),
            'status' => 'pending',
            'payment_method' => 'cash_on_delivery',
            'payment_status' => 'pending',
            'subtotal' => 100,
            'shipping_fee' => 10,
            'tax' => 0,
            'discount' => 0,
            'total' => 110,
            'delivery_address' => ['city' => 'صنعاء', 'address_line' => 'حدة'],
        ], $overrides));
    }

    private function deliveryFor(
        DeliveryDriver $driver,
        User $customer,
        string $status = 'assigned',
        ?string $otp = null,
        array $orderOverrides = [],
    ): Delivery {
        $order = $this->orderFor($customer, $orderOverrides);

        return Delivery::create([
            'order_id' => $order->id,
            'delivery_driver_id' => $driver->id,
            'delivery_address' => ['city' => 'صنعاء', 'address_line' => 'حدة'],
            'delivery_latitude' => 15.3694,
            'delivery_longitude' => 44.1910,
            'status' => $status,
            'delivery_fee' => 25,
            'assigned_at' => now(),
            'arrived_at' => $status === 'arrived' ? now() : null,
            'delivery_otp_hash' => $otp !== null ? Hash::make($otp) : null,
            'delivery_otp_expires_at' => $otp !== null ? now()->addHours(24) : null,
        ]);
    }

    public function test_driver_cannot_read_another_drivers_delivery(): void
    {
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        [$owner, $ownerDriver] = $this->driver();
        [$intruder] = $this->driver();
        $delivery = $this->deliveryFor($ownerDriver, $customer);

        Sanctum::actingAs($intruder);
        $this->getJson("/api/delivery/deliveries/{$delivery->id}")->assertForbidden();
        $this->postJson("/api/delivery/deliveries/{$delivery->id}/status", ['status' => 'accepted'])->assertForbidden();
        $this->getJson('/api/delivery/deliveries')->assertOk()->assertJsonCount(0, 'data');
    }

    public function test_pending_driver_cannot_touch_delivery_endpoints(): void
    {
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        [$pendingUser, $pendingDriver] = $this->driver(['status' => 'pending'], ['status' => 'pending']);
        $delivery = $this->deliveryFor($pendingDriver, $customer);

        Sanctum::actingAs($pendingUser);
        $this->getJson("/api/delivery/deliveries/{$delivery->id}")->assertForbidden();
        $this->getJson('/api/delivery/dashboard')->assertForbidden();
    }

    public function test_driver_cannot_transition_to_delivered_without_otp(): void
    {
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        [$user, $driver] = $this->driver();
        $delivery = $this->deliveryFor($driver, $customer, 'arrived', '1234');

        Sanctum::actingAs($user);
        $this->postJson("/api/delivery/deliveries/{$delivery->id}/status", ['status' => 'delivered'])
            ->assertStatus(422);
        $this->assertSame('arrived', $delivery->fresh()->status);
    }

    public function test_driver_cannot_cancel_assigned_delivery(): void
    {
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        [$user, $driver] = $this->driver();
        $delivery = $this->deliveryFor($driver, $customer, 'assigned', '1234');

        Sanctum::actingAs($user);
        $this->postJson("/api/delivery/deliveries/{$delivery->id}/status", ['status' => 'cancelled'])
            ->assertForbidden();
        $this->assertSame('assigned', $delivery->fresh()->status);
    }

    public function test_otp_locks_after_repeated_wrong_attempts(): void
    {
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        [$user, $driver] = $this->driver();
        $delivery = $this->deliveryFor($driver, $customer, 'arrived', '1234');

        Sanctum::actingAs($user);
        for ($attempt = 0; $attempt < Delivery::OTP_MAX_ATTEMPTS - 1; $attempt++) {
            $this->postJson("/api/delivery/deliveries/{$delivery->id}/confirm", ['otp' => '9999'])
                ->assertStatus(422);
        }

        // The 5th wrong attempt triggers the lock immediately (429).
        $this->postJson("/api/delivery/deliveries/{$delivery->id}/confirm", ['otp' => '9999'])
            ->assertStatus(429);

        // Locked now: even the correct code is refused until the lock expires.
        $this->postJson("/api/delivery/deliveries/{$delivery->id}/confirm", ['otp' => '1234'])
            ->assertStatus(429);
        $this->assertSame('arrived', $delivery->fresh()->status);
        $this->assertNotNull($delivery->fresh()->delivery_otp_locked_until);
    }

    public function test_correct_otp_completes_delivery_and_creates_single_earning(): void
    {
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        [$user, $driver] = $this->driver();
        $delivery = $this->deliveryFor($driver, $customer, 'arrived', '4321');

        Sanctum::actingAs($user);
        $this->postJson("/api/delivery/deliveries/{$delivery->id}/confirm", ['otp' => '4321'])->assertOk();

        $fresh = $delivery->fresh();
        $this->assertSame('delivered', $fresh->status);
        $this->assertNull($fresh->delivery_otp_hash);
        $this->assertSame('delivered', $fresh->order->fresh()->status);
        $this->assertSame(1, DeliveryEarning::query()->where('delivery_id', $delivery->id)->count());
    }

    public function test_driver_cannot_rewrite_customer_destination_coordinates(): void
    {
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        [$user, $driver] = $this->driver();
        $delivery = $this->deliveryFor($driver, $customer, 'out_for_delivery', '1234');

        Sanctum::actingAs($user);
        // Destination fields are no longer accepted by the endpoint.
        $this->putJson("/api/delivery/deliveries/{$delivery->id}/location", [
            'delivery_latitude' => 1.0,
            'delivery_longitude' => 1.0,
        ])->assertStatus(422);

        $this->putJson("/api/delivery/deliveries/{$delivery->id}/location", [
            'latitude' => 15.35,
            'longitude' => 44.20,
        ])->assertOk();

        $fresh = $delivery->fresh();
        $this->assertEqualsWithDelta(15.3694, (float) $fresh->delivery_latitude, 0.0001);
        $this->assertEqualsWithDelta(44.1910, (float) $fresh->delivery_longitude, 0.0001);
        $this->assertDatabaseHas('delivery_location_logs', [
            'delivery_id' => $delivery->id,
            'delivery_driver_id' => $driver->id,
        ]);
    }

    public function test_driver_without_approved_documents_cannot_start_shift(): void
    {
        [$user, $driver] = $this->driver();

        Sanctum::actingAs($user);
        $this->putJson('/api/delivery/availability', ['is_available' => true])
            ->assertStatus(422)
            ->assertJsonPath('code', 'documents_pending');

        DeliveryDocument::create([
            'delivery_driver_id' => $driver->id,
            'document_type' => 'driver_license',
            'review_status' => 'approved',
            'expires_at' => now()->addYear(),
        ]);

        $this->putJson('/api/delivery/availability', ['is_available' => true])
            ->assertOk()
            ->assertJsonPath('data.is_available', true);
    }

    public function test_expired_document_blocks_shift_start(): void
    {
        [$user, $driver] = $this->driver();
        DeliveryDocument::create([
            'delivery_driver_id' => $driver->id,
            'document_type' => 'vehicle_insurance',
            'review_status' => 'approved',
            'expires_at' => now()->subDay(),
        ]);

        Sanctum::actingAs($user);
        $this->putJson('/api/delivery/availability', ['is_available' => true])
            ->assertStatus(422)
            ->assertJsonPath('code', 'documents_expired');
    }

    public function test_payout_request_cannot_exceed_available_balance(): void
    {
        [$user, $driver] = $this->driver();
        DeliveryDocument::create([
            'delivery_driver_id' => $driver->id,
            'document_type' => 'national_id',
            'review_status' => 'approved',
        ]);
        DeliveryEarning::create([
            'delivery_id' => $this->deliveryFor(
                $driver,
                User::factory()->create(['role' => 'customer', 'status' => 'active']),
                'delivered',
                null,
                ['payment_method' => 'card', 'payment_status' => 'paid'],
            )->id,
            'delivery_driver_id' => $driver->id,
            'amount' => 50,
            'commission_amount' => 5,
            'net_amount' => 45,
            'status' => 'pending',
        ]);
        $driver->update(['identity_data' => ['payout_method' => 'bank_transfer']]);

        Sanctum::actingAs($user);
        $this->postJson('/api/delivery/payouts', ['amount' => 500, 'idempotency_key' => 'over-balance'])->assertStatus(422);
        $this->postJson('/api/delivery/payouts', ['amount' => 10, 'idempotency_key' => 'below-minimum'])->assertStatus(422); // below minimum
        $this->postJson('/api/delivery/payouts', ['amount' => 30])->assertStatus(422)->assertJsonValidationErrors('idempotency_key');
        $this->postJson('/api/delivery/payouts', ['amount' => 30, 'idempotency_key' => 'wrong-account', 'client_user_id' => $user->id + 1000])->assertStatus(409);
        $this->assertSame(0, DeliveryPayout::query()->where('delivery_driver_id', $driver->id)->count());
        $this->postJson('/api/delivery/payouts', ['amount' => 30, 'idempotency_key' => 'valid-payout', 'client_user_id' => $user->id])->assertCreated();
        $this->assertSame(1, DeliveryPayout::query()->where('delivery_driver_id', $driver->id)->count());
    }

    public function test_payout_review_is_idempotent_for_admins(): void
    {
        $admin = $this->superAdmin();
        [$user, $driver] = $this->driver();
        DeliveryDocument::create([
            'delivery_driver_id' => $driver->id,
            'document_type' => 'national_id',
            'review_status' => 'approved',
        ]);

        $delivery = $this->deliveryFor($driver, User::factory()->create(['role' => 'customer', 'status' => 'active']),
            'delivered', null, ['payment_method' => 'card', 'payment_status' => 'paid']);
        DeliveryEarning::create([
            'delivery_id' => $delivery->id,
            'delivery_driver_id' => $driver->id,
            'amount' => 120,
            'commission_amount' => 12,
            'net_amount' => 108,
            'status' => 'pending',
        ]);
        // Use the real reservation flow so this represents a new, allocated
        // payout. Unallocated historical payouts are tested as a manual hold.
        $payout = app(\App\Services\Delivery\DeliveryPayoutService::class)
            ->requestPayout($driver, 100, 'bank_transfer', 'DPO-TEST-1');

        Sanctum::actingAs($admin);
        $this->putJson("/api/admin/delivery/payouts/{$payout->id}", ['status' => 'paid'])->assertOk();
        // A second approval must not be possible.
        $this->putJson("/api/admin/delivery/payouts/{$payout->id}", ['status' => 'paid'])->assertStatus(422);
    }

    public function test_customer_session_revocation_keeps_current_session(): void
    {
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $current = $customer->createToken('phone-a');
        $other = $customer->createToken('phone-b');

        $this->getJson('/api/customer/sessions', ['Authorization' => 'Bearer ' . $current->plainTextToken])
            ->assertOk()
            ->assertJsonCount(2, 'data');

        $this->postJson('/api/customer/sessions/logout-others', [], ['Authorization' => 'Bearer ' . $current->plainTextToken])
            ->assertOk();

        $this->assertDatabaseHas('personal_access_tokens', ['id' => $current->accessToken->id]);
        $this->assertDatabaseMissing('personal_access_tokens', ['id' => $other->accessToken->id]);
    }

    public function test_delivery_password_reset_flow_invalidates_sessions(): void
    {
        [$user] = $this->driver();
        $user->createToken('phone');
        $this->assertDatabaseCount('personal_access_tokens', 1);

        $response = $this->postJson('/api/delivery/forgot-password', ['email' => $user->email])->assertOk();
        $code = $response->json('debug_code');
        $this->assertNotNull($code);

        $this->postJson('/api/delivery/verify-reset-code', ['email' => $user->email, 'code' => $code])->assertOk();
        $this->postJson('/api/delivery/reset-password', [
            'email' => $user->email,
            'code' => $code,
            'password' => 'NewPassword@2026',
            'password_confirmation' => 'NewPassword@2026',
        ])->assertOk();

        $this->assertTrue(Hash::check('NewPassword@2026', $user->fresh()->password));
        $this->assertDatabaseCount('personal_access_tokens', 0);
    }

    public function test_driver_registration_requires_consents_and_cannot_escalate_role(): void
    {
        $payload = [
            'name' => 'سائق جديد',
            'email' => 'driver-consent@example.com',
            'phone' => '771112233',
            'password' => 'Password@123',
            'password_confirmation' => 'Password@123',
            'role' => 'admin',
        ];

        $this->postJson('/api/delivery/register', $payload)->assertStatus(422);

        $this->postJson('/api/delivery/register', array_merge($payload, [
            'accept_terms' => true,
            'accept_privacy' => true,
            'accept_field_policy' => true,
        ]))->assertCreated();

        $created = User::query()->where('email', 'driver-consent@example.com')->firstOrFail();
        $this->assertSame('delivery', $created->role);
        $this->assertSame('pending', $created->status);
    }

    public function test_admin_cannot_reach_delivery_driver_routes(): void
    {
        $admin = User::factory()->create(['role' => 'admin', 'status' => 'active']);
        Sanctum::actingAs($admin);

        $this->getJson('/api/delivery/dashboard')->assertForbidden();
        $this->getJson('/api/delivery/notifications')->assertForbidden();
    }

    public function test_delivery_driver_cannot_reach_admin_delivery_ops(): void
    {
        [$user] = $this->driver();
        Sanctum::actingAs($user);

        $this->getJson('/api/admin/delivery/shifts')->assertForbidden();
    }
}
