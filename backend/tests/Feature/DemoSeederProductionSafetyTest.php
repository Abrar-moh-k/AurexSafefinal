<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\Category;
use App\Models\InventoryLocation;
use App\Models\InventoryStock;
use App\Models\Product;
use App\Models\User;
use Database\Seeders\CybersecurityProductSeeder;
use Database\Seeders\DatabaseSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class DemoSeederProductionSafetyTest extends TestCase
{
    use RefreshDatabase;

    public function test_both_separately_invokable_demo_seeders_refuse_production_before_database_changes(): void
    {
        $previous = $this->app->environment();
        $this->app->instance('env', 'production');
        try {
            foreach ([DatabaseSeeder::class, CybersecurityProductSeeder::class] as $seeder) {
                try {
                    // Bypass Laravel's production prompt to verify the
                    // seeder's own guard even if Artisan is run with --force.
                    $this->app->make($seeder)->run();
                    $this->fail("{$seeder} must not run in production.");
                } catch (\RuntimeException $exception) {
                    $this->assertStringContainsString('disabled in production', $exception->getMessage());
                }
            }
        } finally {
            $this->app->instance('env', $previous);
        }
        $this->assertSame(0, User::query()->count());
        $this->assertSame(0, Category::query()->count());
        $this->assertSame(0, Product::query()->count());
    }

    public function test_cyber_demo_stock_is_explicit_and_reseeding_preserves_existing_skus(): void
    {
        $this->seed(DatabaseSeeder::class);
        $legacy = Product::query()->where('sku', 'FE-ABC-6KG')->firstOrFail();
        $legacyVendor = $legacy->vendor_id;
        $legacy->update(['sku' => 'AX-CYB-UTM-02']);
        InventoryStock::query()->where('product_id', $legacy->id)->delete();

        $this->seed(CybersecurityProductSeeder::class);
        $demoUser = User::query()->where('email', 'cyber.vendor@aurexsafe.test')->firstOrFail();
        $product = Product::query()->where('sku', 'AX-CYB-FIDO2-01')->firstOrFail();
        $this->assertNotSame($legacyVendor, $product->vendor_id);
        $this->assertSame($demoUser->id, $product->vendor->user_id);
        $location = InventoryLocation::query()->where('vendor_id', $product->vendor_id)->where('code', 'DEMO-SEED')->firstOrFail();
        $stock = InventoryStock::query()->where('location_id', $location->id)->where('product_id', $product->id)->firstOrFail();
        $this->assertSame(60, $product->stock_quantity);
        $this->assertSame(60, $stock->available_quantity);

        $customer = User::query()->where('email', 'customer@aurexsafe.test')->firstOrFail();
        $this->actingAs($customer, 'sanctum')->postJson('/api/customer/cart', ['product_id' => $product->id, 'quantity' => 2])->assertOk();
        $this->postJson('/api/customer/orders', [
            'delivery_address' => ['governorate' => 'Test', 'city' => 'Test', 'district' => 'Test', 'street' => 'Test'],
            'payment_method' => 'cash_on_delivery',
        ])->assertCreated();
        $this->seed(CybersecurityProductSeeder::class);
        $this->assertSame(58, $product->fresh()->stock_quantity);
        $this->assertSame(58, $stock->fresh()->available_quantity);
        $this->assertSame($legacyVendor, $legacy->fresh()->vendor_id);
        $this->assertSame(20, $legacy->fresh()->stock_quantity);
        $this->assertSame(0, InventoryStock::query()->where('product_id', $legacy->id)->count());
    }
}
