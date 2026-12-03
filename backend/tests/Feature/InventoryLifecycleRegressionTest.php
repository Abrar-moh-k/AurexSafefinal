<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\Category;
use App\Models\Order;
use App\Models\Product;
use App\Models\ProductVariant;
use App\Models\User;
use App\Models\Vendor;
use App\Services\VendorInventoryService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/** Synthetic regression tests for cross-client inventory integrity. */
class InventoryLifecycleRegressionTest extends TestCase
{
    use RefreshDatabase;

    private function vendorAndCategory(): array
    {
        $user = User::factory()->create(['role' => 'vendor', 'status' => 'active']);
        $vendor = Vendor::create(['user_id' => $user->id, 'store_name' => 'Inventory Vendor', 'status' => 'active']);
        $category = Category::create(['name' => 'Inventory Category', 'status' => 'active']);
        return [$user, $vendor, $category];
    }

    public function test_product_edit_preserves_location_ledger_and_records_real_delta(): void
    {
        [$user, $vendor, $category] = $this->vendorAndCategory();
        Sanctum::actingAs($user);
        $body = ['name' => 'Inventory item', 'description' => 'A description long enough for testing.', 'category_id' => $category->id, 'price' => 100, 'stock_quantity' => 10];
        $id = $this->postJson('/api/vendor/products', $body)->assertCreated()->json('data.id');
        $location = app(VendorInventoryService::class)->ensureDefaultLocation($vendor);
        $this->assertDatabaseHas('inventory_stocks', ['product_id' => $id, 'location_id' => $location->id, 'available_quantity' => 10]);
        $body['stock_quantity'] = 15;
        $this->putJson('/api/vendor/products/' . $id, $body)->assertOk();
        $this->assertDatabaseHas('products', ['id' => $id, 'stock_quantity' => 15]);
        $this->assertDatabaseHas('inventory_stocks', ['product_id' => $id, 'location_id' => $location->id, 'available_quantity' => 15]);
        $this->assertDatabaseHas('inventory_movements', ['product_id' => $id, 'movement_type' => 'adjustment', 'quantity_before' => 10, 'quantity_after' => 15, 'quantity_change' => 5]);
    }

    public function test_customer_checkout_decrements_the_only_location_stock(): void
    {
        [, $vendor, $category] = $this->vendorAndCategory();
        $product = Product::create(['vendor_id' => $vendor->id, 'category_id' => $category->id, 'name' => 'Checkout item', 'description' => 'Synthetic inventory item', 'price' => 100, 'stock_quantity' => 10, 'status' => 'approved']);
        $inventory = app(VendorInventoryService::class);
        $location = $inventory->ensureDefaultLocation($vendor);
        \App\Models\InventoryStock::create(['location_id' => $location->id, 'product_id' => $product->id, 'available_quantity' => 10]);
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        Sanctum::actingAs($customer);
        $this->postJson('/api/customer/cart', ['product_id' => $product->id, 'quantity' => 2])->assertOk();
        $this->postJson('/api/customer/orders', [
            'delivery_address' => ['governorate' => 'صنعاء', 'city' => 'صنعاء', 'district' => 'حدة', 'street' => 'شارع الاختبار'],
            'payment_method' => 'cash_on_delivery',
        ])->assertCreated();
        $this->assertSame(8, $product->fresh()->stock_quantity);
        $this->assertDatabaseHas('inventory_stocks', ['product_id' => $product->id, 'location_id' => $location->id, 'available_quantity' => 8]);
    }

    public function test_legacy_variant_cancellation_requires_inventory_reconciliation(): void
    {
        [$user, $vendor, $category] = $this->vendorAndCategory();
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $product = Product::create(['vendor_id' => $vendor->id, 'category_id' => $category->id, 'name' => 'Variant item', 'price' => 50, 'stock_quantity' => 5, 'status' => 'approved']);
        $variant = ProductVariant::create(['product_id' => $product->id, 'name' => 'Size', 'value' => 'Large', 'stock_quantity' => 3, 'is_active' => true]);
        $order = Order::create(['customer_id' => $customer->id, 'order_number' => 'INV-CANCEL-1', 'status' => 'pending', 'payment_method' => 'cash_on_delivery', 'payment_status' => 'pending', 'subtotal' => 100, 'shipping_fee' => 20, 'tax' => 0, 'discount' => 0, 'total' => 120, 'delivery_address' => ['city' => 'صنعاء']]);
        $order->items()->create(['product_id' => $product->id, 'variant_id' => $variant->id, 'vendor_id' => $vendor->id, 'product_name' => 'Variant item', 'unit_price' => 50, 'quantity' => 2, 'line_total' => 100]);
        Sanctum::actingAs($user);
        // A legacy order has no record of which location was debited. Do not
        // invent a location or silently increase either balance on cancellation.
        $this->putJson('/api/vendor/orders/' . $order->id . '/status', ['status' => 'cancelled', 'reason' => 'Synthetic cancellation'])->assertStatus(422);
        $this->assertSame(3, $variant->fresh()->stock_quantity);
        $this->assertSame(5, $product->fresh()->stock_quantity);
        $this->assertSame('pending', $order->fresh()->status);
    }

    public function test_vendor_can_import_the_exported_csv_file_contract(): void
    {
        [$user, $vendor, $category] = $this->vendorAndCategory();
        $product = Product::create(['vendor_id' => $vendor->id, 'category_id' => $category->id, 'name' => 'CSV item', 'price' => 50, 'stock_quantity' => 10, 'status' => 'approved']);
        $location = app(VendorInventoryService::class)->ensureDefaultLocation($vendor);
        \App\Models\InventoryStock::create(['location_id' => $location->id, 'product_id' => $product->id, 'available_quantity' => 10]);
        Sanctum::actingAs($user);
        $csv = "\xEF\xBB\xBFproduct_id,sku,barcode,name,stock_quantity,reserved_quantity,available_quantity,low_stock_threshold\r\n{$product->id},ABC,,\"Synthetic, item\",15,0,15,3\r\n";
        $this->post('/api/vendor/inventory/import', [
            'file' => UploadedFile::fake()->createWithContent('inventory.csv', $csv),
        ], ['Accept' => 'application/json'])->assertOk()->assertJsonPath('data.updated_count', 1);
        $this->assertSame(15, $product->fresh()->stock_quantity);
        $this->assertSame(3, $product->fresh()->low_stock_threshold);
    }

    public function test_invalid_or_ambiguous_csv_is_rejected_before_any_stock_change(): void
    {
        [$user, $vendor, $category] = $this->vendorAndCategory();
        $product = Product::create(['vendor_id' => $vendor->id, 'category_id' => $category->id, 'name' => 'CSV item', 'price' => 50, 'stock_quantity' => 10, 'status' => 'approved']);
        Sanctum::actingAs($user);
        $files = [
            "product_id,stock_quantity\n{$product->id},15\n{$product->id},not-a-number\n",
            "product_id,product_id,stock_quantity\n{$product->id},{$product->id},15\n",
            "product_id,stock_quantity\n" . str_repeat("{$product->id},15\n", 501),
        ];
        foreach ($files as $csv) {
            $this->post('/api/vendor/inventory/import', [
                'file' => UploadedFile::fake()->createWithContent('invalid.csv', $csv),
            ], ['Accept' => 'application/json'])->assertStatus(422);
            $this->assertSame(10, $product->fresh()->stock_quantity);
        }
        $this->post('/api/vendor/inventory/import', [
            'rows' => [['product_id' => $product->id, 'stock_quantity' => 15]],
            'file' => UploadedFile::fake()->createWithContent('valid.csv', "product_id,stock_quantity\n{$product->id},15\n"),
        ], ['Accept' => 'application/json'])->assertStatus(422);
        $this->assertSame(10, $product->fresh()->stock_quantity);
    }
}
