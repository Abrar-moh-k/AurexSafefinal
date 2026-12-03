<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\Delivery;
use App\Models\DeliveryDriver;
use App\Models\DeliveryDocument;
use App\Models\DeliveryLocationLog;
use App\Models\DeliveryOffer;
use App\Models\DeliveryRating;
use App\Models\Order;
use App\Models\OrderItem;
use App\Models\Role as AdminRole;
use App\Models\User;
use App\Models\Vendor;
use App\Services\Delivery\DeliveryMatchingService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/**
 * Functional tests for the AurexSafe Hybrid Courier Matching Engine.
 */
class DeliveryMatchingEngineTest extends TestCase
{
    use RefreshDatabase;

    private DeliveryMatchingService $matching;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed();
        $this->matching = app(DeliveryMatchingService::class);
    }

    private function makeDriver(array $overrides = []): array
    {
        $user = User::factory()->create(['role' => 'delivery', 'status' => 'active', 'phone' => '777' . rand(100000, 999999)]);
        $driver = DeliveryDriver::create(array_merge([
            'user_id' => $user->id,
            'application_number' => 'DRV-' . rand(100000, 999999),
            'city' => 'صنعاء',
            'area' => 'السبعين',
            'vehicle_type' => 'motorcycle',
            'vehicle_number' => 'SA-' . rand(1000, 9999),
            'status' => 'active',
            'is_available' => true,
        ], $overrides));
        DeliveryDocument::create([
            'delivery_driver_id' => $driver->id,
            'document_type' => 'driver_license',
            'review_status' => 'approved',
            'expires_at' => now()->addYear(),
        ]);

        return [$user, $driver];
    }

    private function makeDelivery(): Delivery
    {
        $vendor = Vendor::factory()->create(['status' => 'active']);
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $order = Order::create([
            'customer_id' => $customer->id,
            'order_number' => 'ORD-MATCH-' . rand(1000, 9999),
            'status' => 'confirmed',
            'payment_method' => 'card',
            'payment_status' => 'paid',
            'subtotal' => 100,
            'shipping_fee' => 10,
            'tax' => 0,
            'discount' => 0,
            'total' => 110,
            'delivery_address' => ['city' => 'صنعاء', 'area' => 'السبعين', 'address_line' => 'شارع السبعين'],
        ]);
        OrderItem::create(['order_id' => $order->id, 'vendor_id' => $vendor->id, 'product_id' => null, 'quantity' => 2, 'unit_price' => 50]);

        return Delivery::create([
            'order_id' => $order->id,
            'status' => Delivery::STATUS_UNASSIGNED,
            'pickup_latitude' => 15.3520,
            'pickup_longitude' => 44.2070,
            'delivery_latitude' => 15.3694,
            'delivery_longitude' => 44.1910,
            'delivery_address' => ['city' => 'صنعاء', 'area' => 'السبعين', 'address_line' => 'شارع السبعين'],
        ]);
    }

    private function location(DeliveryDriver $driver, float $lat, float $lng): void
    {
        DeliveryLocationLog::create([
            'delivery_driver_id' => $driver->id,
            'latitude' => $lat,
            'longitude' => $lng,
            'accuracy' => 20,
            'recorded_at' => now(),
        ]);
    }

    private function rating(DeliveryDriver $driver, float $value): void
    {
        DeliveryRating::create(['delivery_driver_id' => $driver->id, 'rating' => $value]);
    }

    private function superAdmin(): User
    {
        $admin = User::factory()->create(['role' => 'admin', 'status' => 'active']);
        $role = AdminRole::query()->firstOrCreate(['slug' => 'super-admin'], ['name' => 'Super Admin', 'description' => 'Full access']);
        $admin->adminRoles()->syncWithoutDetaching([$role->id]);
        return $admin;
    }

    public function test_closer_higher_rated_driver_is_ranked_first_and_receives_offer(): void
    {
        [$userA, $driverA] = $this->makeDriver();
        [$userB, $driverB] = $this->makeDriver();

        // A is close to the pickup and well rated; B is far and poorly rated.
        $this->location($driverA, 15.3525, 44.2075);
        $this->location($driverB, 15.5200, 44.4800);
        $this->rating($driverA, 5.0);
        $this->rating($driverB, 3.0);

        $delivery = $this->makeDelivery();
        $result = $this->matching->runMatching($delivery);

        $this->assertFalse($result['no_candidate']);
        $this->assertNotNull($result['offer']);
        $this->assertSame($driverA->id, (int) $result['offer']->delivery_driver_id);
        $this->assertCount(2, $result['candidates']);
        // Ranked descending: A first.
        $this->assertSame($driverA->id, $result['candidates'][0]['driver_id']);
    }

    public function test_bayesian_rating_prefers_many_good_ratings_over_two_perfect_ones(): void
    {
        [$userA, $driverA] = $this->makeDriver();
        [$userB, $driverB] = $this->makeDriver();

        $this->location($driverA, 15.3520, 44.2070);
        $this->location($driverB, 15.3520, 44.2070);
        // A: 4.85 from 200 ratings; B: 5.0 from 2 ratings.
        for ($i = 0; $i < 200; $i++) {
            $this->rating($driverA, 4.85);
        }
        $this->rating($driverB, 5.0);
        $this->rating($driverB, 5.0);

        $delivery = $this->makeDelivery();
        $result = $this->matching->runMatching($delivery);

        $this->assertSame($driverA->id, (int) $result['offer']->delivery_driver_id);
    }

    public function test_first_reject_advances_to_next_candidate(): void
    {
        [$userA, $driverA] = $this->makeDriver();
        [$userB, $driverB] = $this->makeDriver();
        $this->location($driverA, 15.3520, 44.2070);
        $this->location($driverB, 15.3525, 44.2075);
        $this->rating($driverA, 5.0);
        $this->rating($driverB, 4.0);

        $delivery = $this->makeDelivery();
        $first = $this->matching->runMatching($delivery)['offer'];
        $this->assertSame($driverA->id, (int) $first->delivery_driver_id);

        $this->matching->rejectOffer($first, $userA->id, 'سبب رفض');

        $pending = DeliveryOffer::query()->where('delivery_id', $delivery->id)->where('status', DeliveryOffer::STATUS_PENDING)->first();
        $this->assertNotNull($pending);
        $this->assertSame($driverB->id, (int) $pending->delivery_driver_id);
        $this->assertDatabaseHas('delivery_offers', ['id' => $first->id, 'status' => DeliveryOffer::STATUS_REJECTED]);
    }

    public function test_accept_locks_assignment_and_prevents_double_accept(): void
    {
        [$userA, $driverA] = $this->makeDriver();
        [$userB, $driverB] = $this->makeDriver();
        $this->location($driverA, 15.3520, 44.2070);
        $this->rating($driverA, 5.0);

        $delivery = $this->makeDelivery();
        $offer = $this->matching->runMatching($delivery)['offer'];

        $result = $this->matching->acceptOffer($offer, $userA->id);
        $this->assertSame(Delivery::STATUS_ASSIGNED, $result->status);
        $this->assertDatabaseHas('delivery_offers', ['id' => $offer->id, 'status' => DeliveryOffer::STATUS_ACCEPTED]);

        // Re-accepting the same offer is rejected.
        try {
            $this->matching->acceptOffer($offer, $userA->id);
            $this->fail('Expected the duplicate accept to be rejected.');
        } catch (\Symfony\Component\HttpKernel\Exception\HttpException $e) {
            $this->assertTrue(true);
        }
    }

    public function test_another_driver_cannot_accept_a_foreign_offer(): void
    {
        [$userA, $driverA] = $this->makeDriver();
        [$userB, $driverB] = $this->makeDriver();
        $this->location($driverA, 15.3520, 44.2070);
        $this->rating($driverA, 5.0);

        $delivery = $this->makeDelivery();
        $offer = $this->matching->runMatching($delivery)['offer'];

        $this->expectException(\Symfony\Component\HttpKernel\Exception\HttpException::class);
        $this->matching->acceptOffer($offer, $userB->id);
    }

    public function test_no_eligible_driver_sets_awaiting_reassignment_and_alerts_admin(): void
    {
        [, $driver] = $this->makeDriver(['is_available' => false]);
        $delivery = $this->makeDelivery();

        $result = $this->matching->runMatching($delivery);

        $this->assertTrue($result['no_candidate']);
        $this->assertDatabaseHas('deliveries', ['id' => $delivery->id, 'status' => Delivery::STATUS_AWAITING_REASSIGNMENT]);
        $this->assertDatabaseHas('admin_notifications', ['type' => 'delivery_matching']);
    }

    public function test_inactive_or_undocumented_drivers_are_excluded_with_reason(): void
    {
        [, $suspended] = $this->makeDriver(['status' => 'suspended', 'is_available' => false]);
        [, $noDocs] = $this->makeDriver();
        DeliveryDocument::query()->where('delivery_driver_id', $noDocs->id)->update(['review_status' => 'pending']);

        $delivery = $this->makeDelivery();
        $result = $this->matching->runMatching($delivery);

        $this->assertTrue($result['no_candidate']);
        $reasons = \App\Models\DeliveryMatchingLog::query()
            ->where('delivery_id', $delivery->id)
            ->where('event', 'excluded')
            ->pluck('exclusion_reason')
            ->all();
        $this->assertNotEmpty($reasons);
    }

    public function test_expired_offers_advance_to_next_candidate(): void
    {
        [$userA, $driverA] = $this->makeDriver();
        [$userB, $driverB] = $this->makeDriver();
        $this->location($driverA, 15.3520, 44.2070);
        $this->location($driverB, 15.3525, 44.2075);
        $this->rating($driverA, 5.0);
        $this->rating($driverB, 4.0);

        $delivery = $this->makeDelivery();
        $first = $this->matching->runMatching($delivery)['offer'];
        // Force the first offer to expire.
        $first->forceFill(['expires_at' => now()->subMinute()])->save();

        $this->matching->expireOffers();

        $this->assertDatabaseHas('delivery_offers', ['id' => $first->id, 'status' => DeliveryOffer::STATUS_EXPIRED]);
        $pending = DeliveryOffer::query()->where('delivery_id', $delivery->id)->where('status', DeliveryOffer::STATUS_PENDING)->first();
        $this->assertNotNull($pending);
        $this->assertSame($driverB->id, (int) $pending->delivery_driver_id);
    }

    public function test_admin_can_manually_assign_a_driver(): void
    {
        [, $driver] = $this->makeDriver();
        $delivery = $this->makeDelivery();
        $admin = $this->superAdmin();
        Sanctum::actingAs($admin);

        $this->postJson('/api/admin/delivery/matching/' . $delivery->id . '/assign', [
            'delivery_driver_id' => $driver->id,
        ])->assertOk()->assertJsonPath('data.status', Delivery::STATUS_ASSIGNED);

        $this->assertDatabaseHas('deliveries', ['id' => $delivery->id, 'delivery_driver_id' => $driver->id, 'status' => Delivery::STATUS_ASSIGNED]);
    }

    public function test_admin_can_run_matching_and_view_candidates(): void
    {
        [, $driver] = $this->makeDriver();
        $this->location($driver, 15.3520, 44.2070);
        $this->rating($driver, 5.0);
        $delivery = $this->makeDelivery();
        $admin = $this->superAdmin();
        Sanctum::actingAs($admin);

        $this->getJson('/api/admin/delivery/matching/' . $delivery->id)
            ->assertOk()
            ->assertJsonStructure(['success', 'data' => ['candidates', 'excluded', 'config', 'offers', 'logs']]);

        $this->postJson('/api/admin/delivery/matching/' . $delivery->id . '/run')
            ->assertOk()
            ->assertJsonPath('data.no_candidate', false)
            ->assertJsonPath('data.offer.driver_id', $driver->id);
    }

    public function test_driver_can_list_and_respond_to_offers(): void
    {
        [$userA, $driverA] = $this->makeDriver();
        $this->location($driverA, 15.3520, 44.2070);
        $this->rating($driverA, 5.0);
        $delivery = $this->makeDelivery();
        $offer = $this->matching->runMatching($delivery)['offer'];

        Sanctum::actingAs($userA);
        $this->getJson('/api/delivery/offers')->assertOk()->assertJsonCount(1, 'data');
        $this->postJson('/api/delivery/offers/' . $offer->id . '/accept')->assertOk()->assertJsonPath('data.status', Delivery::STATUS_ASSIGNED);
    }

    public function test_stale_gps_deprioritizes_driver(): void
    {
        [$userA, $driverA] = $this->makeDriver();
        [$userB, $driverB] = $this->makeDriver();

        // Both equidistant from the pickup, equally rated; the only differentiator
        // is GPS freshness. A's location is stale (older than the 10-minute window).
        $this->location($driverA, 15.3520, 44.2070);
        $this->rating($driverA, 4.5);
        $this->rating($driverB, 4.5);
        $this->location($driverB, 15.3520, 44.2070);
        DeliveryLocationLog::query()
            ->where('delivery_driver_id', $driverA->id)
            ->update(['recorded_at' => now()->subMinutes(30)]);

        $delivery = $this->makeDelivery();
        $result = $this->matching->runMatching($delivery);

        $this->assertSame($driverB->id, (int) $result['offer']->delivery_driver_id);
        $gpsScores = array_column($result['candidates'], 'gps_score', 'driver_id');
        $this->assertGreaterThan((float) $gpsScores[$driverA->id], (float) $gpsScores[$driverB->id]);
    }

    public function test_gps_far_out_of_range_is_treated_as_unreliable(): void
    {
        [$userA, $driverA] = $this->makeDriver();
        [$userB, $driverB] = $this->makeDriver();

        // A's coordinates are physically impossible (latitude > 90).
        $this->location($driverA, 200.0, 200.0);
        $this->location($driverB, 15.3520, 44.2070);
        $this->rating($driverA, 5.0);
        $this->rating($driverB, 5.0);

        $delivery = $this->makeDelivery();
        $result = $this->matching->runMatching($delivery);

        $this->assertSame($driverB->id, (int) $result['offer']->delivery_driver_id);
        $gpsScores = array_column($result['candidates'], 'gps_score', 'driver_id');
        // Impossible coordinates zero out the sanity component, dropping A below B.
        $this->assertLessThan(1.0, (float) $gpsScores[$driverA->id]);
        $this->assertGreaterThan((float) $gpsScores[$driverA->id], (float) $gpsScores[$driverB->id]);
    }

    public function test_rerun_does_not_create_duplicate_offers(): void
    {
        [$userA, $driverA] = $this->makeDriver();
        [$userB, $driverB] = $this->makeDriver();
        $this->location($driverA, 15.3520, 44.2070);
        $this->rating($driverA, 5.0);

        $delivery = $this->makeDelivery();
        $this->matching->runMatching($delivery);
        $this->matching->rerun($delivery);

        $pendingCount = DeliveryOffer::query()->where('delivery_id', $delivery->id)->where('status', DeliveryOffer::STATUS_PENDING)->count();
        $this->assertSame(1, $pendingCount);
    }
}
