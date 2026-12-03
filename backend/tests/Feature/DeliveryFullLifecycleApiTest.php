<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\Role as AdminRole;
use App\Models\Delivery;
use App\Models\DeliveryDocument;
use App\Models\DeliveryDriver;
use App\Models\DeliveryEarning;
use App\Models\DeliveryLocationLog;
use App\Models\DeliveryReward;
use App\Models\DeliveryShift;
use App\Models\Order;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/**
 * End-to-end functional & financial lifecycle tests for AurexSafe Delivery.
 */
class DeliveryFullLifecycleApiTest extends TestCase
{
    use RefreshDatabase;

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

    private function activeDriver(): array
    {
        $user = User::factory()->create([
            'role' => 'delivery',
            'status' => 'active',
            'phone' => '777123456',
            'password' => 'DriverPass@2026',
        ]);

        $driver = DeliveryDriver::create([
            'user_id' => $user->id,
            'application_number' => 'DRV-20261122-TEST',
            'city' => 'صنعاء',
            'area' => 'حدة',
            'vehicle_type' => 'motorcycle',
            'vehicle_number' => 'SA-9001',
            'status' => 'active',
            'is_available' => false,
            'identity_data' => [
                'payout_method' => 'bank_transfer',
                'payout_account_masked' => '****4567',
            ],
        ]);

        DeliveryDocument::create([
            'delivery_driver_id' => $driver->id,
            'document_type' => 'driver_license',
            'review_status' => 'approved',
            'expires_at' => now()->addYear(),
        ]);

        return [$user, $driver];
    }

    public function test_driver_registration_approval_and_login_by_phone(): void
    {
        $registerResponse = $this->postJson('/api/delivery/register', [
            'name' => 'أحمد المندوب',
            'email' => 'ahmed.driver@example.com',
            'phone' => '777888999',
            'password' => 'Secret@2026',
            'password_confirmation' => 'Secret@2026',
            'city' => 'صنعاء',
            'area' => 'السبعين',
            'vehicle_type' => 'motorcycle',
            'vehicle_number' => 'YE-7741',
            'vehicle_make' => 'Honda',
            'vehicle_model' => 'CG125',
            'vehicle_year' => 2024,
            'vehicle_color' => 'أحمر',
            'accept_terms' => true,
            'accept_privacy' => true,
            'accept_field_policy' => true,
        ])->assertCreated();

        $registerResponse
            ->assertJsonPath('success', true)
            ->assertJsonPath('account_status', 'pending')
            ->assertJsonStructure(['application_number', 'submitted_at', 'missing_documents']);

        // Pending driver cannot log in yet; structured 403 payload is returned.
        $this->postJson('/api/delivery/login', [
            'identifier' => '777888999',
            'password' => 'Secret@2026',
        ])
            ->assertForbidden()
            ->assertJsonPath('account_status', 'pending');

        $driver = DeliveryDriver::query()->firstOrFail();
        $admin = $this->superAdmin();
        Sanctum::actingAs($admin);

        $this->putJson("/api/admin/delivery-drivers/{$driver->id}/status", [
            'status' => 'active',
        ])->assertOk();

        // Now login by phone succeeds.
        $this->postJson('/api/delivery/login', [
            'identifier' => '777888999',
            'password' => 'Secret@2026',
        ])
            ->assertOk()
            ->assertJsonStructure(['token', 'user']);
    }

    public function test_full_delivery_lifecycle_with_status_logs_gps_sync_otp_and_rewards(): void
    {
        [$user, $driver] = $this->activeDriver();
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $admin = $this->superAdmin();

        $order = Order::create([
            'customer_id' => $customer->id,
            'order_number' => 'ORD-LIFE-001',
            'status' => 'confirmed',
            'payment_method' => 'card',
            'payment_status' => 'paid',
            'subtotal' => 200,
            'shipping_fee' => 30,
            'tax' => 0,
            'discount' => 0,
            'total' => 230,
            'delivery_address' => ['city' => 'صنعاء', 'area' => 'حدة', 'address_line' => 'شارع حدة'],
        ]);

        Sanctum::actingAs($admin);
        $assigned = $this->postJson("/api/admin/orders/{$order->id}/delivery/assign", [
            'delivery_driver_id' => $driver->id,
            'delivery_fee' => 35,
            'pickup_latitude' => 15.3520,
            'pickup_longitude' => 44.2070,
            'delivery_latitude' => 15.3694,
            'delivery_longitude' => 44.1910,
        ])->assertOk();

        $deliveryId = (int) $assigned->json('data.id');
        $delivery = Delivery::query()->findOrFail($deliveryId);
        // Set deterministic OTP hash for test verification.
        $delivery->forceFill([
            'delivery_otp_hash' => Hash::make('5678'),
            'delivery_otp_expires_at' => now()->addHours(2),
        ])->save();

        Sanctum::actingAs($user);

        // Start availability
        $this->putJson('/api/delivery/availability', ['is_available' => true])
            ->assertOk()
            ->assertJsonPath('data.is_available', true);

        // Progress through every valid state
        foreach (['accepted', 'picking_up', 'picked_up', 'out_for_delivery'] as $nextStatus) {
            $this->postJson("/api/delivery/deliveries/{$deliveryId}/status", [
                'status' => $nextStatus,
                'latitude' => 15.3550,
                'longitude' => 44.2010,
            ])->assertOk()->assertJsonPath('data.status', $nextStatus);
        }

        // Cannot go offline while carrying an in-transit delivery
        $this->putJson('/api/delivery/availability', ['is_available' => false])
            ->assertStatus(422)
            ->assertJsonPath('code', 'active_deliveries_in_transit');

        // Offline batch location sync with idempotent client_event_id deduplication
        $syncPayload = [
            'points' => [
                [
                    'client_event_id' => 'evt-gps-001',
                    'delivery_id' => $deliveryId,
                    'latitude' => 15.3600,
                    'longitude' => 44.1960,
                    'accuracy' => 6.5,
                    'speed' => 8.2,
                    'heading' => 140.0,
                    'recorded_at' => now()->subMinute()->toIso8601String(),
                ],
                [
                    'client_event_id' => 'evt-gps-002',
                    'delivery_id' => $deliveryId,
                    'latitude' => 15.3650,
                    'longitude' => 44.1930,
                    'accuracy' => 5.0,
                    'recorded_at' => now()->toIso8601String(),
                ],
            ],
        ];
        $this->postJson('/api/delivery/sync/locations', $syncPayload)
            ->assertOk()
            ->assertJsonPath('data.synced', 2)
            ->assertJsonPath('data.duplicates', 0);

        // Re-submitting same events deduplicates cleanly
        $this->postJson('/api/delivery/sync/locations', $syncPayload)
            ->assertOk()
            ->assertJsonPath('data.synced', 0)
            ->assertJsonPath('data.duplicates', 2);

        $this->assertSame(2, DeliveryLocationLog::query()->where('delivery_id', $deliveryId)->count());

        // A real synthetic campaign progresses on verified delivery; the
        // separate points/tiers policy remains intentionally unspecified.
        DeliveryReward::create([
            'delivery_driver_id' => $driver->id,
            'reward_type' => 'bonus',
            'title' => 'Synthetic campaign',
            'amount' => 20,
            'progress' => 0,
            'target' => 1,
            'status' => 'pending',
        ]);

        // Mark arrived & confirm with 4-digit OTP
        $this->postJson("/api/delivery/deliveries/{$deliveryId}/status", ['status' => 'arrived'])
            ->assertOk();

        $this->postJson("/api/delivery/deliveries/{$deliveryId}/confirm", [
            'otp' => '5678',
            'recipient_name' => 'خالد العميل',
            'notes' => 'تم التسليم عند الباب',
        ])
            ->assertOk()
            ->assertJsonPath('data.status', 'delivered')
            ->assertJsonPath('data.proof.recipient_name', 'خالد العميل');

        // Verify earning & reward were automatically credited
        $this->assertDatabaseHas('delivery_earnings', [
            'delivery_id' => $deliveryId,
            'delivery_driver_id' => $driver->id,
            'amount' => 35.00,
        ]);

        // Verify dashboard, earnings report, performance & rewards endpoints
        $this->getJson('/api/delivery/dashboard')
            ->assertOk()
            ->assertJsonPath('data.completed', 1)
            ->assertJsonPath('data.earnings', 31.5);

        $this->getJson('/api/delivery/earnings/report?period=month')
            ->assertOk()
            ->assertJsonPath('data.deliveries_count', 1);

        $this->getJson('/api/delivery/performance')
            ->assertOk()
            ->assertJsonPath('data.completed_deliveries', 1);

        $this->getJson('/api/delivery/rewards')
            ->assertOk()
            ->assertJsonMissingPath('data.points')
            ->assertJsonPath('data.total_earned', 20)
            ->assertJsonPath('data.history.0.title', 'Synthetic campaign')
            ->assertJsonPath('data.history.0.status', 'awarded');

        // Idempotent payout request
        $payout1 = $this->postJson('/api/delivery/payouts', [
            'amount' => 30,
            'idempotency_key' => 'payout-key-001',
        ])->assertCreated();

        $payout2 = $this->postJson('/api/delivery/payouts', [
            'amount' => 30,
            'idempotency_key' => 'payout-key-001',
        ])->assertOk();

        $this->assertSame($payout1->json('data.id'), $payout2->json('data.id'));
    }

    public function test_shift_booking_start_end_and_profile_vehicle_persistence(): void
    {
        [$user, $driver] = $this->activeDriver();
        $shift = DeliveryShift::create([
            'zone' => 'صنعاء - حدة',
            'start_at' => now()->addMinutes(5),
            'end_at' => now()->addHours(4),
            'status' => 'available',
        ]);

        Sanctum::actingAs($user);

        $this->postJson("/api/delivery/shifts/{$shift->id}/book")->assertOk();
        $this->postJson("/api/delivery/shifts/{$shift->id}/start")->assertOk();
        $this->assertTrue((bool) $driver->fresh()->is_available);

        $this->postJson("/api/delivery/shifts/{$shift->id}/end")->assertOk();
        $this->assertFalse((bool) $driver->fresh()->is_available);

        $this->getJson('/api/delivery/shifts/history')
            ->assertOk()
            ->assertJsonPath('meta.completed', 1);

        // Profile vehicle extended fields persist into identity_data
        $this->putJson('/api/delivery/profile/vehicle', [
            'vehicle_type' => 'car',
            'vehicle_number' => 'YE-8888',
            'vehicle_make' => 'Toyota',
            'vehicle_model' => 'Corolla',
            'vehicle_year' => 2023,
            'vehicle_color' => 'أبيض',
            'payout_method' => 'wallet',
            'payout_account' => '777123456',
        ])
            ->assertOk()
            ->assertJsonPath('data.vehicle_model', 'Corolla')
            ->assertJsonPath('data.vehicle_year', 2023)
            ->assertJsonPath('data.vehicle_color', 'أبيض');

        // Exercise an actual persisted Sanctum token, not Sanctum::actingAs's
        // mocked token, because registration updates the token's device name.
        $token = $user->createToken('lifecycle-device')->plainTextToken;
        app('auth')->forgetGuards();
        $this->withHeader('Authorization', 'Bearer ' . $token)->postJson('/api/delivery/device-token', [
            'device_name' => 'Pixel 8',
            'platform' => 'android',
            'fcm_token' => 'fcm-test-token-12345',
        ])->assertOk();

        $this->assertDatabaseHas('delivery_device_tokens', [
            'delivery_driver_id' => $driver->id,
            'device_token' => 'fcm-test-token-12345',
        ]);
    }
}
