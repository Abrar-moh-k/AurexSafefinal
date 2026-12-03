<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\Category;
use App\Models\InventoryLocation;
use App\Models\InventoryStock;
use App\Models\Order;
use App\Models\Product;
use App\Models\ProductVariant;
use App\Models\Role;
use App\Models\User;
use App\Models\Vendor;
use App\Services\VendorInventoryService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/** Synthetic multi-location checkout and cancellation contracts. */
class InventoryAllocationContractTest extends TestCase
{
    use RefreshDatabase;

    private function setupProduct(int $stock = 10): array
    {
        $vendorUser = User::factory()->create(['role' => 'vendor', 'status' => 'active']);
        $vendor = Vendor::create(['user_id' => $vendorUser->id, 'store_name' => 'Synthetic', 'status' => 'active']);
        $category = Category::create(['name' => 'Synthetic', 'status' => 'active']);
        $product = Product::create(['vendor_id' => $vendor->id, 'category_id' => $category->id, 'name' => 'Item', 'description' => 'Synthetic description', 'price' => 100, 'stock_quantity' => $stock, 'status' => 'approved']);
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        return [$vendorUser, $vendor, $category, $product, $customer];
    }

    private function allocateOpening(Vendor $vendor, Product $product, ?ProductVariant $variant = null): InventoryLocation
    {
        $inventory = app(VendorInventoryService::class);
        $location = $inventory->ensureDefaultLocation($vendor);
        InventoryStock::create(['location_id' => $location->id, 'product_id' => $product->id, 'product_variant_id' => $variant?->id, 'available_quantity' => $variant?->stock_quantity ?? $product->stock_quantity, 'reserved_quantity' => (int) ($variant?->reserved_quantity ?? $product->reserved_quantity ?? 0)]);
        return $location;
    }

    private function checkout(User $customer): \Illuminate\Testing\TestResponse
    {
        Sanctum::actingAs($customer);
        return $this->postJson('/api/customer/orders', [
            'delivery_address' => ['governorate' => 'صنعاء', 'city' => 'صنعاء', 'district' => 'حدة', 'street' => 'شارع الاختبار'],
            'payment_method' => 'cash_on_delivery',
        ]);
    }

    public function test_split_checkout_and_vendor_cancellation_restore_the_exact_locations_once(): void
    {
        [$vendorUser, $vendor, $category, $product, $customer] = $this->setupProduct();
        $default = $this->allocateOpening($vendor, $product);
        $other = InventoryLocation::create(['vendor_id' => $vendor->id, 'name' => 'Other warehouse', 'code' => 'OTHER', 'type' => 'warehouse', 'city' => 'Test', 'is_default' => false, 'is_active' => true]);
        app(VendorInventoryService::class)->adjustStock($vendor, $product->id, 'transfer', 4, 'Synthetic transfer', locationId: $default->id, targetLocationId: $other->id);
        Sanctum::actingAs($customer);
        $this->postJson('/api/customer/cart', ['product_id' => $product->id, 'quantity' => 8])->assertOk();
        $orderId = $this->checkout($customer)->assertCreated()->json('data.id');
        $item = Order::findOrFail($orderId)->items()->firstOrFail();
        $this->assertSame(2, $product->fresh()->stock_quantity);
        $this->assertDatabaseHas('inventory_stocks', ['product_id' => $product->id, 'location_id' => $default->id, 'available_quantity' => 0]);
        $this->assertDatabaseHas('inventory_stocks', ['product_id' => $product->id, 'location_id' => $other->id, 'available_quantity' => 2]);
        $this->assertDatabaseHas('order_item_stock_allocations', ['order_item_id' => $item->id, 'location_id' => $default->id, 'quantity' => 6, 'restored_at' => null]);
        $this->assertDatabaseHas('order_item_stock_allocations', ['order_item_id' => $item->id, 'location_id' => $other->id, 'quantity' => 2, 'restored_at' => null]);
        Sanctum::actingAs($vendorUser);
        $this->getJson('/api/vendor/orders/' . $orderId . '/packing-slip')->assertOk()
            ->assertJsonPath('data.items.0.stock_allocations.0.location_id', $default->id)
            ->assertJsonPath('data.items.0.stock_allocations.1.location_id', $other->id);
        $this->putJson('/api/vendor/orders/' . $orderId . '/status', ['status' => 'cancelled', 'reason' => 'Synthetic cancellation'])->assertOk();
        $this->assertSame(10, $product->fresh()->stock_quantity);
        $this->assertDatabaseHas('inventory_stocks', ['product_id' => $product->id, 'location_id' => $default->id, 'available_quantity' => 6]);
        $this->assertDatabaseHas('inventory_stocks', ['product_id' => $product->id, 'location_id' => $other->id, 'available_quantity' => 4]);
        $this->assertSame(2, \DB::table('order_item_stock_allocations')->where('order_item_id', $item->id)->whereNotNull('restored_at')->count());
        $this->putJson('/api/vendor/orders/' . $orderId . '/status', ['status' => 'cancelled', 'reason' => 'Repeat'])->assertStatus(422);
        $this->assertSame(10, $product->fresh()->stock_quantity);
    }

    public function test_inactive_or_mismatched_location_stock_fails_closed_without_changing_cart_or_stock(): void
    {
        [, $vendor, , $product, $customer] = $this->setupProduct();
        $default = $this->allocateOpening($vendor, $product);
        $other = InventoryLocation::create(['vendor_id' => $vendor->id, 'name' => 'Inactive', 'code' => 'INACTIVE', 'type' => 'warehouse', 'city' => 'Test', 'is_default' => false, 'is_active' => true]);
        app(VendorInventoryService::class)->adjustStock($vendor, $product->id, 'transfer', 6, 'Synthetic transfer', locationId: $default->id, targetLocationId: $other->id);
        $other->update(['is_active' => false]);
        Sanctum::actingAs($customer);
        $this->postJson('/api/customer/cart', ['product_id' => $product->id, 'quantity' => 5])->assertOk();
        $this->checkout($customer)->assertStatus(422);
        $this->assertSame(10, $product->fresh()->stock_quantity);
        $this->assertDatabaseCount('orders', 0);
        $other->update(['is_active' => true]);
        InventoryStock::where('product_id', $product->id)->where('location_id', $default->id)->update(['available_quantity' => 3]);
        $this->checkout($customer)->assertStatus(422);
        $this->assertSame(10, $product->fresh()->stock_quantity);
        $this->assertDatabaseCount('orders', 0);
    }

    public function test_legacy_unallocated_balance_is_not_assigned_to_a_warehouse_implicitly(): void
    {
        [, , , $product, $customer] = $this->setupProduct();
        Sanctum::actingAs($customer);
        $this->postJson('/api/customer/cart', ['product_id' => $product->id, 'quantity' => 2])->assertOk();
        $this->checkout($customer)->assertStatus(422);
        $this->assertSame(10, $product->fresh()->stock_quantity);
        $this->assertDatabaseCount('inventory_stocks', 0);
        $this->assertDatabaseCount('orders', 0);
        // An unrelated movement must not silently assign this unknown old
        // balance to whichever location happens to be the default.
        try {
            app(VendorInventoryService::class)->adjustStock($product->vendor, $product->id, 'restock', 1, 'Synthetic receipt');
            $this->fail('An unallocated legacy balance was silently assigned');
        } catch (\Symfony\Component\HttpKernel\Exception\HttpException $e) {
            $this->assertSame(422, $e->getStatusCode());
        }
        $this->assertSame(10, $product->fresh()->stock_quantity);
        $this->assertDatabaseCount('inventory_stocks', 0);
    }

    public function test_variant_checkout_and_admin_cancellation_preserve_parent_and_variant_balances(): void
    {
        [, $vendor, , $product, $customer] = $this->setupProduct();
        $a = ProductVariant::create(['product_id' => $product->id, 'name' => 'Size', 'value' => 'Small', 'stock_quantity' => 4, 'is_active' => true]);
        $b = ProductVariant::create(['product_id' => $product->id, 'name' => 'Size', 'value' => 'Large', 'stock_quantity' => 6, 'is_active' => true]);
        $location = $this->allocateOpening($vendor, $product, $a);
        $this->allocateOpening($vendor, $product, $b);
        Sanctum::actingAs($customer);
        $this->postJson('/api/customer/cart', ['product_id' => $product->id, 'variant_id' => $a->id, 'quantity' => 2])->assertOk();
        $orderId = $this->checkout($customer)->assertCreated()->json('data.id');
        Sanctum::actingAs($vendor->user);
        $this->getJson('/api/vendor/orders/' . $orderId . '/packing-slip')->assertOk()
            ->assertJsonPath('data.items.0.variant.id', $a->id)
            ->assertJsonPath('data.items.0.variant.value', 'Small');
        $this->assertSame(8, $product->fresh()->stock_quantity);
        $this->assertSame(2, $a->fresh()->stock_quantity);
        $this->assertSame(6, $b->fresh()->stock_quantity);
        $this->assertDatabaseHas('inventory_stocks', ['product_variant_id' => $a->id, 'location_id' => $location->id, 'available_quantity' => 2]);
        $admin = User::factory()->create(['role' => 'admin', 'status' => 'active']);
        $role = Role::firstOrCreate(['slug' => 'super-admin'], ['name' => 'Super Admin', 'description' => 'Test']);
        $admin->adminRoles()->attach($role);
        Sanctum::actingAs($admin);
        $this->putJson('/api/admin/orders/' . $orderId . '/status', ['status' => 'cancelled', 'reason' => 'Synthetic cancellation'])->assertOk();
        $this->assertSame(10, $product->fresh()->stock_quantity);
        $this->assertSame(4, $a->fresh()->stock_quantity);
        $this->assertSame(6, $b->fresh()->stock_quantity);
        $this->assertDatabaseHas('inventory_stocks', ['product_variant_id' => $a->id, 'location_id' => $location->id, 'available_quantity' => 4]);
    }

    public function test_reserved_stock_cannot_be_sold_or_transferred_and_can_be_restored(): void
    {
        [$vendorUser, $vendor, , $product, $customer] = $this->setupProduct();
        $default = $this->allocateOpening($vendor, $product);
        $other = InventoryLocation::create(['vendor_id' => $vendor->id, 'name' => 'Other', 'code' => 'OTHER', 'type' => 'warehouse', 'city' => 'Test', 'is_active' => true]);
        $inventory = app(VendorInventoryService::class);
        $inventory->adjustStock($vendor, $product->id, 'order_reserved', 4, 'Synthetic reservation', locationId: $default->id);
        try {
            $inventory->adjustStock($vendor, $product->id, 'transfer', 7, 'Synthetic invalid transfer', locationId: $default->id, targetLocationId: $other->id);
            $this->fail('Reserved stock was transferred');
        } catch (\Symfony\Component\HttpKernel\Exception\HttpException $e) {
            $this->assertSame(422, $e->getStatusCode());
        }
        Sanctum::actingAs($customer);
        $this->postJson('/api/customer/cart', ['product_id' => $product->id, 'quantity' => 7])->assertStatus(422);
        $this->postJson('/api/customer/cart', ['product_id' => $product->id, 'quantity' => 6])->assertOk();
        $orderId = $this->checkout($customer)->assertCreated()->json('data.id');
        $this->assertSame(4, $product->fresh()->stock_quantity);
        $this->assertSame(4, $product->fresh()->reserved_quantity);
        $this->assertDatabaseHas('inventory_stocks', ['product_id' => $product->id, 'location_id' => $default->id, 'available_quantity' => 4, 'reserved_quantity' => 4]);
        Sanctum::actingAs($vendorUser);
        $this->putJson('/api/vendor/orders/' . $orderId . '/status', ['status' => 'cancelled', 'reason' => 'Synthetic cancellation'])->assertOk();
        $this->assertSame(10, $product->fresh()->stock_quantity);
        $this->assertSame(4, $product->fresh()->reserved_quantity);
    }

    public function test_failure_on_second_product_rolls_back_first_product_allocation(): void
    {
        [, $vendor, $category, $first, $customer] = $this->setupProduct();
        $location = $this->allocateOpening($vendor, $first);
        $second = Product::create(['vendor_id' => $vendor->id, 'category_id' => $category->id, 'name' => 'Second item', 'price' => 25, 'stock_quantity' => 10, 'status' => 'approved']);
        $this->allocateOpening($vendor, $second);
        InventoryStock::where('product_id', $second->id)->where('location_id', $location->id)->update(['available_quantity' => 9]);
        Sanctum::actingAs($customer);
        $this->postJson('/api/customer/cart', ['product_id' => $first->id, 'quantity' => 2])->assertOk();
        $this->postJson('/api/customer/cart', ['product_id' => $second->id, 'quantity' => 2])->assertOk();
        $this->checkout($customer)->assertStatus(422);
        $this->assertSame(10, $first->fresh()->stock_quantity);
        $this->assertDatabaseHas('inventory_stocks', ['product_id' => $first->id, 'location_id' => $location->id, 'available_quantity' => 10]);
        $this->assertDatabaseCount('orders', 0);
        $this->assertDatabaseCount('order_item_stock_allocations', 0);
        $this->assertDatabaseMissing('inventory_movements', ['product_id' => $first->id, 'movement_type' => 'order_fulfilled']);
        $this->assertSame(2, $customer->cart->items()->count());
    }

    public function test_duplicate_cart_rows_are_validated_as_an_aggregate(): void
    {
        [, $vendor, , $product, $customer] = $this->setupProduct(5);
        $this->allocateOpening($vendor, $product);
        $cart = \App\Models\Cart::create(['customer_id' => $customer->id]);
        $cart->items()->create(['product_id' => $product->id, 'quantity' => 3, 'unit_price' => 100]);
        $cart->items()->create(['product_id' => $product->id, 'quantity' => 3, 'unit_price' => 100]);
        $this->checkout($customer)->assertStatus(422);
        $this->assertSame(5, $product->fresh()->stock_quantity);
        $this->assertDatabaseCount('orders', 0);
        $this->assertDatabaseCount('order_item_stock_allocations', 0);
    }

    public function test_product_creation_allocates_each_variant_instead_of_a_duplicate_parent_stock(): void
    {
        [$user, $vendor, $category] = $this->setupProduct(0);
        Sanctum::actingAs($user);
        $response = $this->postJson('/api/vendor/products', [
            'name' => 'Variant item', 'description' => 'Synthetic description long enough', 'category_id' => $category->id,
            'price' => 100, 'stock_quantity' => 10,
            'variants' => [
                ['name' => 'Size', 'value' => 'Small', 'stock_quantity' => 4],
                ['name' => 'Size', 'value' => 'Large', 'stock_quantity' => 6],
            ],
        ])->assertCreated();
        $productId = $response->json('data.id');
        $variants = Product::findOrFail($productId)->variants()->orderBy('id')->get();
        $this->assertCount(2, $variants);
        $this->assertDatabaseHas('inventory_stocks', ['product_id' => $productId, 'product_variant_id' => $variants[0]->id, 'available_quantity' => 4]);
        $this->assertDatabaseHas('inventory_stocks', ['product_id' => $productId, 'product_variant_id' => $variants[1]->id, 'available_quantity' => 6]);
        $this->assertDatabaseMissing('inventory_stocks', ['product_id' => $productId, 'product_variant_id' => null]);
    }

    public function test_multi_vendor_views_are_scoped_and_vendor_cannot_change_global_status(): void
    {
        [$userA, $vendorA, $category, $productA, $customer] = $this->setupProduct(10);
        $productA->update(['name' => 'Visible A']);
        $locationA = $this->allocateOpening($vendorA, $productA);
        $userB = User::factory()->create(['role' => 'vendor', 'status' => 'active']);
        $vendorB = Vendor::create(['user_id' => $userB->id, 'store_name' => 'Private Vendor B', 'status' => 'active']);
        $productB = Product::create(['vendor_id' => $vendorB->id, 'category_id' => $category->id, 'name' => 'Private product B', 'sku' => 'PRIVATE-B-SKU', 'price' => 76, 'stock_quantity' => 7, 'status' => 'approved']);
        $locationB = $this->allocateOpening($vendorB, $productB);
        Sanctum::actingAs($customer);
        $this->postJson('/api/customer/cart', ['product_id' => $productA->id, 'quantity' => 2])->assertOk();
        $this->postJson('/api/customer/cart', ['product_id' => $productB->id, 'quantity' => 3])->assertOk();
        $orderId = $this->checkout($customer)->assertCreated()->json('data.id');
        Sanctum::actingAs($userA);
        foreach (['/api/vendor/orders', '/api/vendor/orders/' . $orderId, '/api/vendor/orders/' . $orderId . '/packing-slip'] as $url) {
            $response = $this->getJson($url)->assertOk();
            $this->assertStringNotContainsString('Private product B', $response->getContent());
            $this->assertStringNotContainsString('Private Vendor B', $response->getContent());
            $this->assertStringNotContainsString('PRIVATE-B-SKU', $response->getContent());
        }
        $this->getJson('/api/vendor/orders')->assertJsonPath('data.0.vendor_can_update_status', false)->assertJsonMissingPath('data.0.total');
        $this->getJson('/api/vendor/orders/' . $orderId)->assertJsonPath('data.vendor_can_update_status', false)->assertJsonMissingPath('data.total');
        $this->putJson('/api/vendor/orders/' . $orderId . '/status', ['status' => 'accepted'])->assertStatus(422);
        $this->putJson('/api/vendor/orders/' . $orderId . '/status', ['status' => 'cancelled', 'reason' => 'Synthetic'])->assertStatus(422);
        $this->assertSame('pending', Order::findOrFail($orderId)->status);
        $this->assertSame(8, $productA->fresh()->stock_quantity);
        $this->assertSame(4, $productB->fresh()->stock_quantity);
        Sanctum::actingAs($userB);
        $this->getJson('/api/vendor/orders/' . $orderId)->assertOk()->assertJsonPath('data.vendor_items.0.product_name', 'Private product B')
            ->assertJsonMissing(['product_name' => 'Visible A']);
        $admin = User::factory()->create(['role' => 'admin', 'status' => 'active']);
        $role = Role::firstOrCreate(['slug' => 'super-admin'], ['name' => 'Super Admin', 'description' => 'Test']);
        $admin->adminRoles()->attach($role);
        Sanctum::actingAs($admin);
        $this->putJson('/api/admin/orders/' . $orderId . '/status', ['status' => 'cancelled', 'reason' => 'Synthetic review'])->assertOk();
        $this->assertDatabaseHas('inventory_stocks', ['product_id' => $productA->id, 'location_id' => $locationA->id, 'available_quantity' => 10]);
        $this->assertDatabaseHas('inventory_stocks', ['product_id' => $productB->id, 'location_id' => $locationB->id, 'available_quantity' => 7]);
    }

    public function test_allocation_evidence_restricts_deletion_and_rollback(): void
    {
        [, $vendor, , $product, $customer] = $this->setupProduct(5);
        $location = $this->allocateOpening($vendor, $product);
        Sanctum::actingAs($customer);
        $this->postJson('/api/customer/cart', ['product_id' => $product->id, 'quantity' => 2])->assertOk();
        $orderId = $this->checkout($customer)->assertCreated()->json('data.id');
        $stock = InventoryStock::where('product_id', $product->id)->firstOrFail();
        foreach ([['inventory_stocks', $stock->id], ['inventory_locations', $location->id], ['orders', $orderId]] as [$table, $id]) {
            try {
                \DB::table($table)->where('id', $id)->delete();
                $this->fail("Deletion of {$table} destroyed allocation evidence");
            } catch (\Illuminate\Database\QueryException $e) {
                $this->assertNotEmpty($e->getMessage());
            }
        }
        $migration = require database_path('migrations/2026_11_22_000045_create_order_item_stock_allocations.php');
        try {
            $migration->down();
            $this->fail('Rollback destroyed allocation evidence');
        } catch (\RuntimeException $e) {
            $this->assertStringContainsString('evidence exists', $e->getMessage());
        }
        $this->assertDatabaseCount('order_item_stock_allocations', 1);
    }

    public function test_variant_return_is_bounded_and_cannot_be_restocked_before_delivery_or_twice(): void
    {
        [$user, $vendor, , $product, $customer] = $this->setupProduct(5);
        $variant = ProductVariant::create(['product_id' => $product->id, 'name' => 'Size', 'value' => 'Small', 'stock_quantity' => 5, 'is_active' => true]);
        $location = $this->allocateOpening($vendor, $product, $variant);
        Sanctum::actingAs($customer);
        $this->postJson('/api/customer/cart', ['product_id' => $product->id, 'variant_id' => $variant->id, 'quantity' => 2])->assertOk();
        $orderId = $this->checkout($customer)->assertCreated()->json('data.id');
        $order = Order::findOrFail($orderId);
        $original = $order->items()->firstOrFail();
        $makeReturn = function (string $number, int $quantity) use ($order, $customer, $vendor, $product, $original) {
            $return = \App\Models\ProductReturn::create(['return_number' => $number, 'order_id' => $order->id,
                'customer_id' => $customer->id, 'vendor_id' => $vendor->id, 'return_type' => 'return',
                'reason' => 'synthetic', 'status' => 'approved_by_vendor', 'requested_refund_amount' => 0]);
            $return->items()->create(['order_item_id' => $original->id, 'product_id' => $product->id,
                'product_name' => 'Synthetic', 'quantity' => $quantity, 'unit_price' => 100, 'line_total' => 100 * $quantity]);
            return $return;
        };
        $first = $makeReturn('RET-SYNTHETIC-1', 2);
        $second = $makeReturn('RET-SYNTHETIC-2', 1);
        $body = ['inspection_notes' => 'Synthetic inspection passed', 'restock_items' => true, 'initiate_refund' => false,
            'restock_location_id' => $location->id, 'item_conditions' => [['id' => $first->items()->firstOrFail()->id, 'condition' => 'saleable']]];
        Sanctum::actingAs($user);
        $this->postJson('/api/vendor/returns/' . $first->id . '/inspect', $body)->assertStatus(422);
        $this->assertSame(3, $variant->fresh()->stock_quantity);
        $order->update(['status' => 'delivered']); // synthetic fixture, not an OTP test
        $this->postJson('/api/vendor/returns/' . $first->id . '/inspect', $body)->assertOk();
        $this->postJson('/api/vendor/returns/' . $first->id . '/inspect', $body)->assertStatus(422);
        $body['item_conditions'][0]['id'] = $second->items()->firstOrFail()->id;
        $this->postJson('/api/vendor/returns/' . $second->id . '/inspect', $body)->assertStatus(422);
        $this->assertSame(5, $product->fresh()->stock_quantity);
        $this->assertSame(5, $variant->fresh()->stock_quantity);
        $this->assertDatabaseHas('inventory_stocks', ['product_variant_id' => $variant->id, 'location_id' => $location->id, 'available_quantity' => 5]);
        $this->assertSame(2, (int) $first->items()->sum('restocked_quantity'));
        $this->assertSame(0, (int) $second->items()->sum('restocked_quantity'));
    }

    public function test_duplicating_a_product_does_not_create_physical_stock(): void
    {
        [$user, $vendor, , $product] = $this->setupProduct(10);
        $this->allocateOpening($vendor, $product);
        Sanctum::actingAs($user);
        $response = $this->postJson('/api/vendor/products/' . $product->id . '/duplicate')->assertCreated();
        $copy = Product::findOrFail($response->json('data.id'));
        $this->assertSame(0, $copy->stock_quantity);
        $this->assertSame(10, $product->fresh()->stock_quantity);
        $this->assertDatabaseMissing('inventory_stocks', ['product_id' => $copy->id, 'available_quantity' => 10]);
    }

    public function test_variant_edit_respects_reservations_and_deactivates_zero_stock_without_deletion(): void
    {
        [$user, $vendor, $category, $product] = $this->setupProduct();
        $a = ProductVariant::create(['product_id' => $product->id, 'name' => 'Size', 'value' => 'Small', 'stock_quantity' => 4, 'is_active' => true]);
        $b = ProductVariant::create(['product_id' => $product->id, 'name' => 'Size', 'value' => 'Large', 'stock_quantity' => 6, 'is_active' => true]);
        $location = $this->allocateOpening($vendor, $product, $a);
        $this->allocateOpening($vendor, $product, $b);
        $inventory = app(VendorInventoryService::class);
        $inventory->adjustStock($vendor, $product->id, 'order_reserved', 2, 'Synthetic reservation', variantId: $a->id);
        $body = ['name' => 'Updated', 'description' => 'Synthetic description long enough', 'category_id' => $category->id, 'price' => 100,
            'stock_quantity' => 7, 'variants' => [
                ['id' => $a->id, 'name' => 'Size', 'value' => 'Small', 'stock_quantity' => 1],
                ['id' => $b->id, 'name' => 'Size', 'value' => 'Large', 'stock_quantity' => 6],
            ]];
        Sanctum::actingAs($user);
        $this->putJson('/api/vendor/products/' . $product->id, $body)->assertStatus(422);
        $this->assertSame(4, $a->fresh()->stock_quantity);
        $this->assertSame(10, $product->fresh()->stock_quantity);
        $body['stock_quantity'] = 4;
        $body['variants'] = [$body['variants'][0] + []];
        $body['variants'][0]['stock_quantity'] = 4;
        $this->putJson('/api/vendor/products/' . $product->id, $body)->assertStatus(422); // cannot remove nonzero B
        $inventory->adjustStock($vendor, $product->id, 'order_released', 2, 'Synthetic release', variantId: $a->id);
        $inventory->adjustStock($vendor, $product->id, 'adjustment', 0, 'Synthetic zero count', variantId: $a->id);
        $body['stock_quantity'] = 8;
        $body['variants'] = [
            ['id' => $b->id, 'name' => 'Size', 'value' => 'Large', 'stock_quantity' => 6],
            ['name' => 'Size', 'value' => 'Medium', 'stock_quantity' => 2],
        ];
        $this->putJson('/api/vendor/products/' . $product->id, $body)->assertOk();
        $this->assertFalse($a->fresh()->is_active);
        $this->assertSame(0, $a->fresh()->stock_quantity);
        $this->assertSame(6, $b->fresh()->stock_quantity);
        $new = $product->variants()->where('value', 'Medium')->firstOrFail();
        $this->assertSame(2, $new->stock_quantity);
        $this->assertSame(8, $product->fresh()->stock_quantity);
        $this->assertDatabaseHas('inventory_stocks', ['product_variant_id' => $new->id, 'location_id' => $location->id, 'available_quantity' => 2]);
    }

    public function test_product_edit_preserves_variant_identity_and_location_stock(): void
    {
        [$user, $vendor, $category, $product] = $this->setupProduct();
        $a = ProductVariant::create(['product_id' => $product->id, 'name' => 'Size', 'value' => 'Small', 'stock_quantity' => 4, 'is_active' => true]);
        $b = ProductVariant::create(['product_id' => $product->id, 'name' => 'Size', 'value' => 'Large', 'stock_quantity' => 6, 'is_active' => true]);
        $location = $this->allocateOpening($vendor, $product, $a);
        $this->allocateOpening($vendor, $product, $b);
        Sanctum::actingAs($user);
        $this->putJson('/api/vendor/products/' . $product->id, [
            'name' => 'Updated Item', 'description' => 'Synthetic description long enough', 'category_id' => $category->id,
            'price' => 100, 'stock_quantity' => 10,
            'variants' => [
                ['id' => $a->id, 'name' => 'Size', 'value' => 'Small revised', 'stock_quantity' => 4, 'is_active' => true],
                ['id' => $b->id, 'name' => 'Size', 'value' => 'Large', 'stock_quantity' => 6, 'is_active' => true],
            ],
        ])->assertOk();
        $this->assertSame('Small revised', $a->fresh()->value);
        $this->assertDatabaseHas('inventory_stocks', ['product_variant_id' => $a->id, 'location_id' => $location->id, 'available_quantity' => 4]);
        $this->assertDatabaseHas('inventory_stocks', ['product_variant_id' => $b->id, 'location_id' => $location->id, 'available_quantity' => 6]);
        $this->assertSame(10, $product->fresh()->stock_quantity);
    }
}
