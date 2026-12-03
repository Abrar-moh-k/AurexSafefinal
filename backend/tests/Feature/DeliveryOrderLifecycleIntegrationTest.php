<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\Category;
use App\Models\Delivery;
use App\Models\DeliveryDriver;
use App\Models\InventoryLocation;
use App\Models\InventoryStock;
use App\Models\Order;
use App\Models\Product;
use App\Models\ProductReturn;
use App\Models\Role;
use App\Models\User;
use App\Models\Vendor;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/** Synthetic checkout -> dispatch -> OTP/cancellation/return interactions. */
class DeliveryOrderLifecycleIntegrationTest extends TestCase
{
    use RefreshDatabase;

    private function fixture(): array
    {
        $vendorUser = User::factory()->create(['role' => 'vendor', 'status' => 'active']);
        $vendor = Vendor::create(['user_id' => $vendorUser->id, 'store_name' => 'Synthetic vendor', 'status' => 'active']);
        $category = Category::create(['name' => 'Synthetic', 'status' => 'active']);
        $product = Product::create(['vendor_id' => $vendor->id, 'category_id' => $category->id, 'name' => 'Synthetic item', 'price' => 100, 'stock_quantity' => 5, 'status' => 'approved']);
        $location = InventoryLocation::create(['vendor_id' => $vendor->id, 'name' => 'Main', 'code' => 'MAIN', 'type' => 'warehouse', 'city' => 'Test', 'is_default' => true, 'is_active' => true]);
        InventoryStock::create(['location_id' => $location->id, 'product_id' => $product->id, 'available_quantity' => 5]);
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $driverUser = User::factory()->create(['role' => 'delivery', 'status' => 'active']);
        $driver = DeliveryDriver::create(['user_id' => $driverUser->id, 'status' => 'active', 'city' => 'Test', 'vehicle_type' => 'car', 'vehicle_number' => 'TEST']);
        $admin = User::factory()->create(['role' => 'admin', 'status' => 'active']);
        $role = Role::firstOrCreate(['slug' => 'super-admin'], ['name' => 'Super Admin', 'description' => 'Test']);
        $admin->adminRoles()->syncWithoutDetaching([$role->id]);

        Sanctum::actingAs($customer);
        $this->postJson('/api/customer/cart', ['product_id' => $product->id, 'quantity' => 2])->assertOk();
        $response = $this->postJson('/api/customer/orders', [
            'delivery_address' => ['governorate' => 'Test', 'city' => 'Test', 'district' => 'Test', 'street' => 'Test street'],
            'payment_method' => 'cash_on_delivery',
        ])->assertCreated();
        $order = Order::findOrFail($response->json('data.id'));
        $this->assertSame(3, $product->fresh()->stock_quantity);
        return compact('vendorUser', 'vendor', 'category', 'product', 'location', 'customer', 'driverUser', 'driver', 'admin', 'order');
    }

    private function prepareAndAssign(array $f): Delivery
    {
        Sanctum::actingAs($f['vendorUser']);
        foreach (['accepted', 'processing', 'ready_for_pickup'] as $status) {
            $this->putJson('/api/vendor/orders/' . $f['order']->id . '/status', ['status' => $status])->assertOk();
        }
        Sanctum::actingAs($f['admin']);
        $assigned = $this->postJson('/api/admin/orders/' . $f['order']->id . '/delivery/assign', [
            'delivery_driver_id' => $f['driver']->id, 'delivery_fee' => 30,
        ])->assertOk();
        $delivery = Delivery::findOrFail($assigned->json('data.id'));
        $delivery->forceFill(['delivery_otp_hash' => Hash::make('4321'), 'delivery_otp_expires_at' => now()->addHour()])->save();
        return $delivery;
    }

    public function test_cancellation_before_pickup_revokes_delivery_and_restores_stock(): void
    {
        $f = $this->fixture();
        $delivery = $this->prepareAndAssign($f);
        Sanctum::actingAs($f['driverUser']);
        $this->postJson('/api/delivery/deliveries/' . $delivery->id . '/status', ['status' => 'accepted'])->assertOk();
        Sanctum::actingAs($f['vendorUser']);
        $this->putJson('/api/vendor/orders/' . $f['order']->id . '/status', ['status' => 'cancelled', 'reason' => 'Synthetic cancellation'])->assertOk();
        $this->assertSame('cancelled', $f['order']->fresh()->status);
        $this->assertSame('cancelled', $delivery->fresh()->status);
        $this->assertNull($delivery->fresh()->delivery_otp_hash);
        $this->assertSame(5, $f['product']->fresh()->stock_quantity);
        $this->assertDatabaseHas('inventory_stocks', ['product_id' => $f['product']->id, 'location_id' => $f['location']->id, 'available_quantity' => 5]);
        $this->assertDatabaseHas('delivery_status_logs', ['delivery_id' => $delivery->id, 'from_status' => 'accepted', 'to_status' => 'cancelled']);
        $this->assertDatabaseHas('delivery_notifications', ['delivery_driver_id' => $f['driver']->id, 'reference_id' => $delivery->id, 'title' => 'أُلغيت مهمة التوصيل']);
        Sanctum::actingAs($f['driverUser']);
        $this->postJson('/api/delivery/deliveries/' . $delivery->id . '/status', ['status' => 'picking_up'])->assertStatus(422);
        $this->postJson('/api/delivery/deliveries/' . $delivery->id . '/confirm', ['otp' => '4321'])->assertStatus(422);
        Sanctum::actingAs($f['admin']);
        $this->postJson('/api/admin/orders/' . $f['order']->id . '/delivery/assign', ['delivery_driver_id' => $f['driver']->id])->assertStatus(422);
        $this->assertDatabaseCount('delivery_proofs', 0);
        $this->assertDatabaseCount('delivery_earnings', 0);
    }

    public function test_pickup_blocks_cancellation_then_otp_delivery_allows_bounded_return(): void
    {
        $f = $this->fixture();
        $delivery = $this->prepareAndAssign($f);
        Sanctum::actingAs($f['driverUser']);
        foreach (['accepted', 'picking_up'] as $status) {
            $this->postJson('/api/delivery/deliveries/' . $delivery->id . '/status', ['status' => $status])->assertOk();
        }
        Sanctum::actingAs($f['vendorUser']);
        $this->putJson('/api/vendor/orders/' . $f['order']->id . '/status', ['status' => 'cancelled', 'reason' => 'Synthetic cancellation'])->assertStatus(422);
        $this->assertSame('ready_for_pickup', $f['order']->fresh()->status);
        $this->assertSame('picking_up', $delivery->fresh()->status);
        $this->assertSame(3, $f['product']->fresh()->stock_quantity);
        Sanctum::actingAs($f['driverUser']);
        foreach (['picked_up', 'out_for_delivery', 'arrived'] as $status) {
            $this->postJson('/api/delivery/deliveries/' . $delivery->id . '/status', ['status' => $status])->assertOk();
        }
        $this->postJson('/api/delivery/deliveries/' . $delivery->id . '/confirm', ['otp' => '4321'])->assertOk();
        $this->assertSame('delivered', $f['order']->fresh()->status);
        $this->assertSame('delivered', $delivery->fresh()->status);
        $this->assertDatabaseCount('delivery_proofs', 1);
        $this->assertDatabaseCount('delivery_earnings', 1);
        Sanctum::actingAs($f['vendorUser']);
        $this->putJson('/api/vendor/orders/' . $f['order']->id . '/status', ['status' => 'cancelled', 'reason' => 'Synthetic cancellation'])->assertStatus(422);
        Sanctum::actingAs($f['admin']);
        $this->putJson('/api/admin/orders/' . $f['order']->id . '/status', ['status' => 'cancelled', 'reason' => 'Synthetic cancellation'])->assertStatus(422);

        // No customer return-creation endpoint exists in this candidate; only
        // the return request is synthetic. Delivery above used real API/OTP.
        $item = $f['order']->items()->firstOrFail();
        $return = ProductReturn::create(['return_number' => 'RET-OTP-' . bin2hex(random_bytes(4)), 'order_id' => $f['order']->id,
            'customer_id' => $f['customer']->id, 'vendor_id' => $f['vendor']->id, 'return_type' => 'return',
            'reason' => 'synthetic', 'status' => 'approved_by_vendor', 'requested_refund_amount' => 0]);
        $return->items()->create(['order_item_id' => $item->id, 'product_id' => $f['product']->id,
            'product_name' => 'Synthetic', 'quantity' => 2, 'unit_price' => 100, 'line_total' => 200]);
        Sanctum::actingAs($f['vendorUser']);
        $body = ['inspection_notes' => 'Synthetic inspected condition', 'restock_items' => true, 'initiate_refund' => false,
            'restock_location_id' => $f['location']->id, 'item_conditions' => [['id' => $return->items()->firstOrFail()->id, 'condition' => 'saleable']]];
        $this->postJson('/api/vendor/returns/' . $return->id . '/inspect', $body)->assertOk();
        $this->postJson('/api/vendor/returns/' . $return->id . '/inspect', $body)->assertStatus(422);
        $this->assertSame(5, $f['product']->fresh()->stock_quantity);
        $this->assertSame(2, (int) $return->items()->sum('restocked_quantity'));
        $this->assertDatabaseHas('inventory_stocks', ['product_id' => $f['product']->id, 'location_id' => $f['location']->id, 'available_quantity' => 5]);
    }

    public function test_reopened_order_with_restored_allocations_cannot_be_delivered(): void
    {
        $f = $this->fixture();
        $delivery = $this->prepareAndAssign($f);
        Sanctum::actingAs($f['vendorUser']);
        $this->putJson('/api/vendor/orders/' . $f['order']->id . '/status', ['status' => 'cancelled', 'reason' => 'Synthetic cancellation'])->assertOk();
        // Model an inconsistent legacy/manual reopen and stale arrived task.
        $f['order']->update(['status' => 'processing']);
        $delivery->refresh()->forceFill(['status' => 'arrived', 'delivery_otp_hash' => Hash::make('4321'), 'delivery_otp_expires_at' => now()->addHour()])->save();
        Sanctum::actingAs($f['driverUser']);
        $this->postJson('/api/delivery/deliveries/' . $delivery->id . '/confirm', ['otp' => '4321'])->assertStatus(409);
        $this->assertSame('processing', $f['order']->fresh()->status);
        $this->assertSame('arrived', $delivery->fresh()->status);
        $this->assertSame(5, $f['product']->fresh()->stock_quantity);
        $this->assertDatabaseCount('delivery_proofs', 0);
        $this->assertDatabaseCount('delivery_earnings', 0);
    }

    public function test_mixed_vendor_order_is_not_dispatched_as_single_pickup(): void
    {
        $f = $this->fixture();
        $otherUser = User::factory()->create(['role' => 'vendor', 'status' => 'active']);
        $otherVendor = Vendor::create(['user_id' => $otherUser->id, 'store_name' => 'Other vendor', 'status' => 'active']);
        $other = Product::create(['vendor_id' => $otherVendor->id, 'category_id' => $f['category']->id, 'name' => 'Other', 'price' => 50, 'stock_quantity' => 0, 'status' => 'approved']);
        $f['order']->items()->create(['product_id' => $other->id, 'vendor_id' => $otherVendor->id, 'product_name' => 'Other', 'quantity' => 1, 'unit_price' => 50, 'line_total' => 50]);
        Sanctum::actingAs($f['admin']);
        $this->postJson('/api/admin/orders/' . $f['order']->id . '/delivery/assign', ['delivery_driver_id' => $f['driver']->id])->assertStatus(422);
        $this->assertDatabaseCount('deliveries', 0);
    }
}
