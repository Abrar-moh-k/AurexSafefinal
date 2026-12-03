<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\InventoryLocation;
use App\Models\InventoryStock;
use App\Models\Product;
use App\Models\User;
use Database\Seeders\DatabaseSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class DemoSeederInventoryTest extends TestCase
{
    use RefreshDatabase;

    public function test_new_demo_inventory_can_be_checked_out_and_reseeding_does_not_reset_or_invent_old_stock(): void
    {
        $this->seed(DatabaseSeeder::class);
        $product = Product::query()->where('sku', 'FE-ABC-6KG')->firstOrFail();
        $location = InventoryLocation::query()->where('vendor_id', $product->vendor_id)->where('code', 'DEMO-SEED')->firstOrFail();
        $stock = InventoryStock::query()->where('location_id', $location->id)->where('product_id', $product->id)->firstOrFail();
        $this->assertSame(20, $product->stock_quantity);
        $this->assertSame(20, $stock->available_quantity);
        $customer = User::query()->where('email', 'customer@aurexsafe.test')->firstOrFail();
        $this->actingAs($customer, 'sanctum')->postJson('/api/customer/cart', ['product_id' => $product->id, 'quantity' => 2])->assertOk();
        $this->postJson('/api/customer/orders', [
            'delivery_address' => ['governorate' => 'Test', 'city' => 'Test', 'district' => 'Test', 'street' => 'Test'],
            'payment_method' => 'cash_on_delivery',
        ])->assertCreated();
        $this->assertSame(18, $product->fresh()->stock_quantity);
        $this->assertSame(18, $stock->fresh()->available_quantity);

        // Simulate a legacy demo row with no known source. Reseeding does not
        // assign it to a location, and does not reset the sold item's stock.
        $legacy = Product::query()->where('sku', 'HK-DOME-2MP')->firstOrFail();
        InventoryStock::query()->where('product_id', $legacy->id)->delete();
        $this->seed(DatabaseSeeder::class);
        $this->assertSame(18, $product->fresh()->stock_quantity);
        $this->assertSame(18, $stock->fresh()->available_quantity);
        $this->assertSame(0, InventoryStock::query()->where('product_id', $legacy->id)->count());
    }
}
