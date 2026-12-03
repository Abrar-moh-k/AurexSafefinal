<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\Delivery;
use App\Models\DeliveryDriver;
use App\Models\DeliveryLocationLog;
use App\Models\Order;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class DeliveryLocationAcknowledgementTest extends TestCase
{
    use RefreshDatabase;

    public function test_batch_acknowledges_only_matching_owned_events_and_guards_account_switches(): void
    {
        $user = User::factory()->create(['role' => 'delivery', 'status' => 'active']);
        $otherUser = User::factory()->create(['role' => 'delivery', 'status' => 'active']);
        $driver = DeliveryDriver::create(['user_id' => $user->id, 'status' => 'active', 'vehicle_type' => 'car', 'vehicle_number' => 'A']);
        $other = DeliveryDriver::create(['user_id' => $otherUser->id, 'status' => 'active', 'vehicle_type' => 'car', 'vehicle_number' => 'B']);
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $order = static fn (string $n) => Order::create(['customer_id' => $customer->id, 'order_number' => $n, 'status' => 'processing', 'subtotal' => 10, 'total' => 10, 'delivery_address' => ['city' => 'Test']]);
        $owned = Delivery::create(['order_id' => $order('GPS-1')->id, 'delivery_driver_id' => $driver->id, 'status' => 'assigned', 'delivery_address' => ['city' => 'Test']]);
        $foreign = Delivery::create(['order_id' => $order('GPS-2')->id, 'delivery_driver_id' => $other->id, 'status' => 'assigned', 'delivery_address' => ['city' => 'Test']]);
        Sanctum::actingAs($user);
        $entry = ['client_event_id' => 'event-owned', 'delivery_id' => $owned->id, 'latitude' => 15.3694001, 'longitude' => 44.1910012,
            'accuracy' => 5.12, 'recorded_at' => '2026-11-22T11:15:00.123+03:00'];
        $foreignEntry = array_merge($entry, ['client_event_id' => 'event-foreign', 'delivery_id' => $foreign->id]);
        $this->postJson('/api/delivery/sync/locations', ['expected_user_id' => $user->id, 'points' => [$entry, $foreignEntry]])
            ->assertOk()->assertJsonPath('data.synced', 1)->assertJsonPath('data.skipped', 1)
            ->assertJsonPath('data.acknowledged_event_ids', ['event-owned'])->assertJsonPath('data.rejected_event_ids', ['event-foreign']);
        $this->postJson('/api/delivery/sync/locations', ['expected_user_id' => $user->id, 'points' => [$entry]])
            ->assertOk()->assertJsonPath('data.duplicates', 1)->assertJsonPath('data.acknowledged_event_ids', ['event-owned']);
        $conflict = array_merge($entry, ['latitude' => 20.0]);
        $this->postJson('/api/delivery/sync/locations', ['expected_user_id' => $user->id, 'points' => [$conflict]])
            ->assertOk()->assertJsonPath('data.conflicts', 1)->assertJsonPath('data.acknowledged_event_ids', [])
            ->assertJsonPath('data.rejected_event_ids', ['event-owned']);
        $new = array_merge($entry, ['client_event_id' => 'event-contradiction']);
        $changed = array_merge($new, ['longitude' => 40.0]);
        $this->postJson('/api/delivery/sync/locations', ['expected_user_id' => $user->id, 'points' => [$new, $changed]])
            ->assertOk()->assertJsonPath('data.synced', 1)->assertJsonPath('data.conflicts', 1)
            ->assertJsonPath('data.acknowledged_event_ids', [])->assertJsonPath('data.rejected_event_ids', ['event-contradiction']);
        $this->postJson('/api/delivery/sync/locations', ['expected_user_id' => $otherUser->id, 'points' => [$entry]])->assertStatus(409);
        $this->putJson('/api/delivery/deliveries/' . $owned->id . '/location', [
            'expected_user_id' => $otherUser->id, 'latitude' => 15, 'longitude' => 44,
        ])->assertStatus(409);
        $this->assertSame(2, DeliveryLocationLog::query()->where('delivery_driver_id', $driver->id)->count());
        $this->assertSame(0, DeliveryLocationLog::query()->where('delivery_driver_id', $other->id)->count());
    }

    public function test_legacy_idless_points_are_counted_but_never_acknowledged_by_id(): void
    {
        $user = User::factory()->create(['role' => 'delivery', 'status' => 'active']);
        $driver = DeliveryDriver::create(['user_id' => $user->id, 'status' => 'active', 'vehicle_type' => 'car', 'vehicle_number' => 'C']);
        Sanctum::actingAs($user);
        $this->postJson('/api/delivery/sync/locations', ['locations' => [['latitude' => 15, 'longitude' => 44]]])
            ->assertOk()->assertJsonPath('data.synced', 1)->assertJsonPath('data.acknowledged_event_ids', []);
        $this->assertSame(1, DeliveryLocationLog::where('delivery_driver_id', $driver->id)->count());
    }
}
