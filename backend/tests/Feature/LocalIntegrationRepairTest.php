<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\Category;
use App\Models\Delivery;
use App\Models\DeliveryDriver;
use App\Models\DeliveryEarning;
use App\Models\Order;
use App\Models\Product;
use App\Models\ProductVariant;
use App\Models\User;
use App\Models\Vendor;
use App\Models\VendorWallet;
use App\Services\Delivery\DeliveryProofService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Storage;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/** Regression evidence for cross-source repairs. All fixtures are synthetic. */
class LocalIntegrationRepairTest extends TestCase
{
    use RefreshDatabase;

    private function driver(): array
    {
        $user = User::factory()->create(['role' => 'delivery', 'status' => 'active', 'password' => 'DriverPassword!']);
        $driver = DeliveryDriver::create([
            'user_id' => $user->id, 'status' => 'active', 'city' => 'صنعاء',
            'vehicle_type' => 'motorcycle', 'vehicle_number' => 'AUDIT-TEST',
        ]);
        return [$user, $driver];
    }

    private function delivery(DeliveryDriver $driver): Delivery
    {
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $order = Order::create([
            'customer_id' => $customer->id, 'order_number' => 'TEST-' . bin2hex(random_bytes(5)),
            'status' => 'confirmed', 'payment_method' => 'card', 'payment_status' => 'paid',
            'subtotal' => 100, 'shipping_fee' => 10, 'tax' => 0, 'discount' => 0,
            'total' => 110, 'delivery_address' => ['city' => 'صنعاء'],
        ]);
        return Delivery::create([
            'order_id' => $order->id, 'delivery_driver_id' => $driver->id, 'status' => 'arrived',
            'delivery_address' => ['city' => 'صنعاء'],
            'delivery_fee' => 40, 'delivery_otp_hash' => Hash::make('4321'),
            'delivery_otp_expires_at' => now()->addHour(), 'arrived_at' => now(),
        ]);
    }

    public function test_cart_variant_survives_the_api_and_checkout_with_correct_stock(): void
    {
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $vendorUser = User::factory()->create(['role' => 'vendor', 'status' => 'active']);
        $vendor = Vendor::create(['user_id' => $vendorUser->id, 'store_name' => 'Test vendor', 'status' => 'active']);
        $category = Category::create(['name' => 'Test category', 'status' => 'active']);
        $product = Product::create(['vendor_id' => $vendor->id, 'category_id' => $category->id, 'name' => 'Test item', 'price' => 100, 'stock_quantity' => 5, 'status' => 'approved']);
        $variant = ProductVariant::create(['product_id' => $product->id, 'name' => 'Size', 'value' => 'Large', 'price' => 120, 'stock_quantity' => 5, 'is_active' => true]);
        $location = app(\App\Services\VendorInventoryService::class)->ensureDefaultLocation($vendor);
        \App\Models\InventoryStock::create(['location_id' => $location->id, 'product_id' => $product->id, 'product_variant_id' => $variant->id, 'available_quantity' => 5]);
        Sanctum::actingAs($customer);
        $this->postJson('/api/customer/cart', ['product_id' => $product->id, 'variant_id' => $variant->id, 'quantity' => 2])
            ->assertOk()->assertJsonPath('data.items.0.variant_id', $variant->id);
        $this->assertDatabaseHas('cart_items', ['product_id' => $product->id, 'product_variant_id' => $variant->id, 'quantity' => 2]);
        $order = $this->postJson('/api/customer/orders', [
            'delivery_address' => ['governorate' => 'صنعاء', 'city' => 'صنعاء', 'district' => 'حدة', 'street' => 'شارع الاختبار'],
            'payment_method' => 'cash_on_delivery',
        ])->assertCreated()->assertJsonPath('data.items.0.variant_id', $variant->id)->assertJsonPath('data.subtotal', 240);
        $this->assertDatabaseHas('order_items', ['order_id' => $order->json('data.id'), 'variant_id' => $variant->id, 'quantity' => 2]);
        $this->assertSame(3, $variant->fresh()->stock_quantity);
        $this->assertSame(3, $product->fresh()->stock_quantity);
    }

    public function test_old_otp_or_stale_status_cannot_complete_delivery_and_attempts_accumulate(): void
    {
        [$user, $driver] = $this->driver();
        $delivery = $this->delivery($driver);
        $stale = Delivery::findOrFail($delivery->id);
        $delivery->forceFill(['delivery_otp_hash' => Hash::make('9876')])->save();
        $service = app(DeliveryProofService::class);
        for ($i = 1; $i <= Delivery::OTP_MAX_ATTEMPTS; $i++) {
            $result = $service->confirmWithOtp($stale, '4321', $user->id);
            $this->assertFalse($result['ok']);
            $this->assertSame($i === Delivery::OTP_MAX_ATTEMPTS ? 429 : 422, $result['status_code']);
            $this->assertSame($i, $delivery->fresh()->delivery_otp_attempts);
        }
        $this->assertSame(429, $service->confirmWithOtp($stale, '9876', $user->id)['status_code']);
        $this->assertSame('arrived', $delivery->fresh()->status);
        $this->assertDatabaseCount('delivery_earnings', 0);

        $other = $this->delivery($driver);
        $staleOther = Delivery::findOrFail($other->id);
        $other->update(['status' => 'failed']);
        $this->assertSame(422, $service->confirmWithOtp($staleOther, '4321', $user->id)['status_code']);
        $this->assertSame('failed', $other->fresh()->status);
    }

    public function test_delivery_evidence_is_persisted_privately_and_scoped_to_the_owner(): void
    {
        Storage::fake('local');
        Storage::fake('public');
        [$owner, $driver] = $this->driver();
        [$intruder] = $this->driver();
        $delivery = $this->delivery($driver);
        Sanctum::actingAs($owner);
        $png = base64_decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/aY0AAAAASUVORK5CYII=');
        $image = UploadedFile::fake()->createWithContent('proof.png', $png);
        $this->post("/api/delivery/deliveries/{$delivery->id}/confirm", [
            'otp' => '4321', 'recipient_name' => 'مستلم اختبار', 'notes' => 'سُلّم في الموقع',
            'latitude' => '15.3500', 'longitude' => '44.2000', 'signature_data' => 'test-signature',
            'proof_image' => $image,
        ], ['Accept' => 'application/json'])->assertOk()
            ->assertJsonPath('data.proof.recipient_name', 'مستلم اختبار')
            ->assertJsonPath('data.proof.notes', 'سُلّم في الموقع')
            ->assertJsonPath('data.proof.signature_captured', true);
        $proof = $delivery->fresh()->proof;
        $this->assertNotNull($proof->proof_image_path);
        Storage::disk('local')->assertExists($proof->proof_image_path);
        Storage::disk('public')->assertMissing($proof->proof_image_path);
        $this->assertNotSame('test-signature', DB::table('delivery_proofs')->where('delivery_id', $delivery->id)->value('signature_data'));
        $this->assertSame('test-signature', $proof->signature_data);
        $this->get("/api/delivery/deliveries/{$delivery->id}/proof/image")->assertOk()->assertHeader('Cache-Control', 'no-store, private');
        Sanctum::actingAs($intruder);
        $this->get("/api/delivery/deliveries/{$delivery->id}/proof/image")->assertForbidden();
        $this->assertSame(1, DeliveryEarning::where('delivery_id', $delivery->id)->count());
    }

    public function test_location_batch_accepts_both_contracts_and_reports_true_duplicates(): void
    {
        [$user, $driver] = $this->driver();
        $delivery = $this->delivery($driver);
        Sanctum::actingAs($user);
        $point = ['delivery_id' => $delivery->id, 'client_event_id' => 'audit-point-1', 'latitude' => 15.3, 'longitude' => 44.2];
        $this->postJson('/api/delivery/sync/locations', ['points' => [$point]])->assertOk()
            ->assertJsonPath('data.synced', 1)->assertJsonPath('data.duplicates', 0);
        $this->postJson('/api/delivery/sync/locations', ['locations' => [$point]])->assertOk()
            ->assertJsonPath('data.synced', 0)->assertJsonPath('data.duplicates', 1);
        $this->postJson('/api/delivery/sync/locations', ['locations' => [$point], 'points' => []])->assertStatus(422);
        $this->assertDatabaseCount('delivery_location_logs', 1);
    }

    public function test_driver_profile_returns_driver_and_clears_only_changed_contact_verification(): void
    {
        [$user, $driver] = $this->driver();
        $user->forceFill(['phone' => '771100001', 'phone_verified_at' => now(), 'email_verified_at' => now()])->save();
        Sanctum::actingAs($user);
        $this->putJson('/api/delivery/profile', ['city' => 'عدن', 'phone' => '771100002', 'current_password' => 'DriverPassword!'])
            ->assertOk()->assertJsonPath('driver.id', $driver->id)->assertJsonPath('driver.city', 'عدن')
            ->assertJsonPath('requires_reverification', true)->assertJsonPath('user.phone_verified_at', null);
        $this->assertNull($user->fresh()->phone_verified_at);
        $this->assertNotNull($user->fresh()->email_verified_at);
    }

    public function test_vendor_withdrawal_reserves_against_all_pending_requests(): void
    {
        $user = User::factory()->create(['role' => 'vendor', 'status' => 'active']);
        $vendor = Vendor::create(['user_id' => $user->id, 'store_name' => 'Synthetic store', 'status' => 'active']);
        VendorWallet::create(['vendor_id' => $vendor->id, 'balance' => 100, 'status' => 'active']);
        Sanctum::actingAs($user);
        $this->postJson('/api/vendor/wallet/withdrawals', ['amount' => 70, 'idempotency_key' => 'audit-withdraw-1'])->assertCreated();
        $this->postJson('/api/vendor/wallet/withdrawals', ['amount' => 40, 'idempotency_key' => 'audit-withdraw-2'])->assertStatus(422);
        $this->getJson('/api/vendor/account/report')->assertOk()->assertJsonPath('data.available_balance', 30);
        $this->assertDatabaseCount('withdrawal_requests', 1);
    }
    public function test_delivery_net_balance_is_not_reopened_by_partial_paid_payout(): void
    {
        [$user, $driver] = $this->driver();
        $driver->update(['identity_data' => ['payout_method' => 'bank_transfer']]);
        $delivery = $this->delivery($driver);
        DeliveryEarning::create([
            'delivery_id' => $delivery->id, 'delivery_driver_id' => $driver->id,
            'amount' => 40, 'commission_amount' => 4, 'net_amount' => 36, 'status' => 'pending',
        ]);
        Sanctum::actingAs($user);
        $this->getJson('/api/delivery/earnings/summary')->assertOk()
            ->assertJsonPath('data.available_balance', 36);
        $this->postJson('/api/delivery/payouts', ['amount' => 37, 'idempotency_key' => 'net-overdraw'])->assertStatus(422);
        $payout = $this->postJson('/api/delivery/payouts', ['amount' => 30, 'idempotency_key' => 'partial-1'])->assertCreated();
        $admin = User::factory()->create(['role' => 'admin', 'status' => 'active']);
        $role = \App\Models\Role::firstOrCreate(['slug' => 'super-admin'], ['name' => 'Super Admin', 'description' => 'Test']);
        $admin->adminRoles()->attach($role);
        Sanctum::actingAs($admin);
        $this->putJson('/api/admin/delivery/payouts/' . $payout->json('data.id'), ['status' => 'paid'])->assertOk();
        Sanctum::actingAs($user);
        $this->getJson('/api/delivery/earnings/summary')->assertOk()->assertJsonPath('data.available_balance', 6);
        $this->postJson('/api/delivery/payouts', ['amount' => 20, 'idempotency_key' => 'partial-2'])->assertStatus(422);
        $this->assertDatabaseCount('delivery_payouts', 1);
    }

    public function test_payout_idempotency_replays_same_request_but_rejects_changed_request(): void
    {
        [$user, $driver] = $this->driver();
        $driver->update(['identity_data' => ['payout_method' => 'bank_transfer']]);
        $delivery = $this->delivery($driver);
        DeliveryEarning::create([
            'delivery_id' => $delivery->id, 'delivery_driver_id' => $driver->id,
            'amount' => 100, 'commission_amount' => 10, 'net_amount' => 90, 'status' => 'pending',
        ]);
        Sanctum::actingAs($user);
        $first = $this->postJson('/api/delivery/payouts', ['amount' => 30, 'idempotency_key' => 'stable-key'])->assertCreated();
        $repeat = $this->postJson('/api/delivery/payouts', ['amount' => 30, 'idempotency_key' => 'stable-key'])->assertOk();
        $this->assertSame($first->json('data.id'), $repeat->json('data.id'));
        $this->postJson('/api/delivery/payouts', ['amount' => 40, 'idempotency_key' => 'stable-key'])->assertStatus(409);
        $this->postJson('/api/delivery/payouts', ['amount' => 30, 'payment_method' => 'wallet', 'idempotency_key' => 'stable-key'])->assertStatus(409);
        $this->withHeader('X-Idempotency-Key', str_repeat('a', 121))
            ->postJson('/api/delivery/payouts', ['amount' => 20])->assertStatus(422);
        $this->assertDatabaseCount('delivery_payouts', 1);
    }

    public function test_shift_booking_and_start_recheck_ownership_conflicts_and_documents(): void
    {
        [$user, $driver] = $this->driver();
        [$other] = $this->driver();
        $shift = \App\Models\DeliveryShift::create([
            'zone' => 'اختبار', 'start_at' => now()->addMinutes(10), 'end_at' => now()->addHours(2), 'status' => 'available',
        ]);
        $overlap = \App\Models\DeliveryShift::create([
            'zone' => 'اختبار', 'start_at' => now()->addMinutes(30), 'end_at' => now()->addHours(3), 'status' => 'available',
        ]);
        Sanctum::actingAs($user);
        $this->postJson("/api/delivery/shifts/{$shift->id}/book")->assertOk();
        $this->postJson("/api/delivery/shifts/{$overlap->id}/book")->assertStatus(422);
        $this->postJson("/api/delivery/shifts/{$shift->id}/start")->assertStatus(422);
        $this->assertFalse((bool) $driver->fresh()->is_available);
        \App\Models\DeliveryDocument::create([
            'delivery_driver_id' => $driver->id, 'document_type' => 'driver_license',
            'review_status' => 'approved', 'expires_at' => now()->addYear(),
        ]);
        Sanctum::actingAs($other);
        $this->postJson("/api/delivery/shifts/{$shift->id}/start")->assertForbidden();
        Sanctum::actingAs($user);
        $this->postJson("/api/delivery/shifts/{$shift->id}/start")->assertOk();
        $this->assertTrue((bool) $driver->fresh()->is_available);
        $this->postJson("/api/delivery/shifts/{$shift->id}/end")->assertOk();
        $this->assertFalse((bool) $driver->fresh()->is_available);
        $this->assertSame('completed', $shift->fresh()->status);
    }

    public function test_proof_rejects_invalid_uploads_and_does_not_change_delivery(): void
    {
        Storage::fake('local');
        [$user, $driver] = $this->driver();
        $delivery = $this->delivery($driver);
        Sanctum::actingAs($user);
        $this->post("/api/delivery/deliveries/{$delivery->id}/confirm", [
            'otp' => '4321', 'proof_image' => UploadedFile::fake()->create('payload.php', 10, 'text/plain'),
        ], ['Accept' => 'application/json'])->assertStatus(422)->assertJsonValidationErrors(['proof_image']);
        $this->assertSame('arrived', $delivery->fresh()->status);
        $this->assertDatabaseCount('delivery_proofs', 0);
        $this->assertCount(0, Storage::disk('local')->allFiles('delivery/proofs'));
    }

    public function test_proof_transaction_failure_rolls_back_database_and_deletes_private_image(): void
    {
        Storage::fake('local');
        [$user, $driver] = $this->driver();
        $delivery = $this->delivery($driver);
        $order = $delivery->order;
        $customer = $order->customer;
        $before = $customer->reward_points;
        $earnings = \Mockery::mock(\App\Services\Delivery\DeliveryEarningsService::class);
        $earnings->shouldReceive('recordForCompletedDelivery')->once()->andThrow(new \RuntimeException('synthetic failure'));
        $this->app->instance(\App\Services\Delivery\DeliveryEarningsService::class, $earnings);
        $png = base64_decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/aY0AAAAASUVORK5CYII=');
        try {
            app(DeliveryProofService::class)->confirmWithOtp($delivery, '4321', $user->id, [], UploadedFile::fake()->createWithContent('proof.png', $png));
            $this->fail('Expected injected failure');
        } catch (\RuntimeException $e) {
            $this->assertSame('synthetic failure', $e->getMessage());
        }
        $this->assertSame('arrived', $delivery->fresh()->status);
        $this->assertSame('confirmed', $order->fresh()->status);
        $this->assertSame($before, $customer->fresh()->reward_points);
        $this->assertDatabaseCount('delivery_proofs', 0);
        $this->assertDatabaseCount('delivery_earnings', 0);
        $this->assertCount(0, Storage::disk('local')->allFiles('delivery/proofs'));
    }

    public function test_driver_contact_update_requires_password_and_revokes_other_real_tokens(): void
    {
        [$user] = $this->driver();
        $user->forceFill(['phone' => '771122334', 'phone_verified_at' => now(), 'email_verified_at' => now()])->save();
        $current = $user->createToken('current');
        $other = $user->createToken('other');
        app('auth')->forgetGuards();
        $this->withHeader('Authorization', 'Bearer ' . $current->plainTextToken)
            ->putJson('/api/delivery/profile', ['email' => 'changed@example.test', 'current_password' => 'incorrect'])
            ->assertStatus(422)->assertJsonValidationErrors(['current_password']);
        $this->assertDatabaseHas('personal_access_tokens', ['id' => $other->accessToken->id]);
        $this->withHeader('Authorization', 'Bearer ' . $current->plainTextToken)
            ->putJson('/api/delivery/profile', ['email' => 'changed@example.test', 'current_password' => 'DriverPassword!'])
            ->assertOk()->assertJsonPath('requires_reverification', true);
        $this->assertNull($user->fresh()->email_verified_at);
        $this->assertNotNull($user->fresh()->phone_verified_at);
        $this->assertDatabaseHas('personal_access_tokens', ['id' => $current->accessToken->id]);
        $this->assertDatabaseMissing('personal_access_tokens', ['id' => $other->accessToken->id]);
    }

    public function test_vendor_inventory_flutter_delta_contract_keeps_location_totals_consistent(): void
    {
        $user = User::factory()->create(['role' => 'vendor', 'status' => 'active']);
        $vendor = Vendor::create(['user_id' => $user->id, 'store_name' => 'Synthetic inventory vendor', 'status' => 'active']);
        $category = Category::create(['name' => 'Test inventory category', 'status' => 'active']);
        $product = Product::create(['vendor_id' => $vendor->id, 'category_id' => $category->id, 'name' => 'Test item', 'price' => 100, 'stock_quantity' => 10, 'status' => 'approved']);
        $default = app(\App\Services\VendorInventoryService::class)->ensureDefaultLocation($vendor);
        \App\Models\InventoryStock::create(['location_id' => $default->id, 'product_id' => $product->id, 'available_quantity' => 10]);
        Sanctum::actingAs($user);
        $locationId = $this->postJson('/api/vendor/inventory/locations', [
            'name' => 'New warehouse', 'code' => 'AUDIT-02', 'city' => 'Sanaa',
        ])->assertCreated()->assertJsonPath('data.type', 'warehouse')->json('data.id');
        $this->postJson('/api/vendor/inventory/adjustments', [
            'product_id' => $product->id, 'location_id' => $locationId, 'delta' => 8,
            'movement_type' => 'restock', 'reason' => 'Synthetic stock receipt',
        ])->assertCreated();
        $this->assertSame(18, $product->fresh()->stock_quantity);
        $this->assertDatabaseHas('inventory_stocks', ['location_id' => $default->id, 'product_id' => $product->id, 'available_quantity' => 10]);
        $this->assertDatabaseHas('inventory_stocks', ['location_id' => $locationId, 'product_id' => $product->id, 'available_quantity' => 8]);
        $this->postJson('/api/vendor/inventory/adjustments', [
            'product_id' => $product->id, 'location_id' => $locationId, 'delta' => -3,
            'movement_type' => 'manual_adjustment', 'reason' => 'Synthetic stock count',
        ])->assertCreated();
        $this->assertSame(15, $product->fresh()->stock_quantity);
        $this->assertDatabaseHas('inventory_movements', ['product_id' => $product->id, 'movement_type' => 'manual_adjustment', 'quantity_change' => -3]);
        $this->postJson('/api/vendor/inventory/adjustments', [
            'product_id' => $product->id, 'location_id' => $locationId, 'delta' => -2,
            'movement_type' => 'damage_writeoff', 'reason' => 'Synthetic damaged units',
        ])->assertCreated();
        $this->assertSame(13, $product->fresh()->stock_quantity);
        $this->assertDatabaseHas('inventory_stocks', ['location_id' => $locationId, 'product_id' => $product->id, 'available_quantity' => 3, 'damaged_quantity' => 2]);
        $this->postJson('/api/vendor/inventory/adjustments', [
            'product_id' => $product->id, 'location_id' => $locationId, 'delta' => -4,
            'movement_type' => 'manual_adjustment', 'reason' => 'Exceeds location stock',
        ])->assertStatus(422);
        $this->postJson('/api/vendor/inventory/adjustments', [
            'product_id' => $product->id, 'location_id' => $locationId, 'delta' => -1,
            'movement_type' => 'restock', 'reason' => 'Invalid receipt sign',
        ])->assertStatus(422);
        $this->assertSame(13, $product->fresh()->stock_quantity);
        $this->getJson('/api/vendor/inventory/movements')->assertOk()->assertJsonPath('data.0.quantity_delta', -2);
    }

}
