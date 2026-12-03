<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\Category;
use App\Models\Product;
use App\Models\User;
use App\Models\Vendor;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class CustomerOrderApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_customer_can_create_track_and_complete_checkout_contract(): void
    {
        $customer = User::factory()->create([
            'role' => 'customer',
            'status' => 'active',
            'phone' => '771234567',
            'address_governorate' => 'صنعاء',
            'address_city' => 'السبعين',
            'address_district' => 'الزراعة',
            'address_street' => 'شارع 14 أكتوبر',
        ]);
        $vendorUser = User::factory()->create(['role' => 'vendor', 'status' => 'active']);
        $vendor = Vendor::create([
            'user_id' => $vendorUser->id,
            'store_name' => 'Order Test Store',
            'status' => 'active',
        ]);
        $category = Category::create([
            'name' => 'Order Test Category',
            'icon' => 'security',
            'status' => 'active',
        ]);
        $product = Product::create([
            'vendor_id' => $vendor->id,
            'category_id' => $category->id,
            'name' => 'Order Test Product',
            'description' => 'Product used by the order feature test.',
            'price' => 100,
            'currency' => 'SAR',
            'image_url' => 'https://placehold.co/100',
            'images' => ['https://placehold.co/100'],
            'sku' => 'ORDER-TEST-01',
            'stock_quantity' => 5,
            'status' => 'approved',
        ]);

        // Synthetic catalog rows must include the explicit opening warehouse allocation.
        $location = app(\App\Services\VendorInventoryService::class)->ensureDefaultLocation($vendor);
        \App\Models\InventoryStock::create(['location_id' => $location->id, 'product_id' => $product->id, 'available_quantity' => 5]);

        $this->actingAs($customer, 'sanctum')
            ->postJson('/api/customer/cart', ['product_id' => $product->id, 'quantity' => 2])
            ->assertOk()
            ->assertJsonPath('data.item_count', 2);

        $create = $this->actingAs($customer, 'sanctum')
            ->postJson('/api/customer/orders', [
                'delivery_address' => [
                    'governorate' => 'صنعاء',
                    'city' => 'السبعين',
                    'district' => 'الزراعة',
                    'street' => 'شارع 14 أكتوبر',
                    'details' => 'بجانب المدرسة',
                ],
                'payment_method' => 'cash_on_delivery',
                'notes' => 'اتصل قبل الوصول',
            ])
            ->assertCreated()
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.status', 'pending')
            ->assertJsonPath('data.status_label', 'قيد المراجعة')
            ->assertJsonPath('data.item_count', 2)
            ->assertJsonPath('data.subtotal', 200)
            ->assertJsonPath('data.shipping_fee', 20)
            ->assertJsonPath('data.tax', 30)
            ->assertJsonPath('data.total', 250)
            ->assertJsonPath('data.delivery_address.city', 'السبعين')
            ->assertJsonPath('data.items.0.product_name', 'Order Test Product');

        $orderId = $create->json('data.id');
        $this->assertNotEmpty($orderId);
        $this->assertSame(3, $product->fresh()->stock_quantity);

        $this->assertDatabaseHas('orders', [
            'id' => $orderId,
            'customer_id' => $customer->id,
            'status' => 'pending',
            'payment_method' => 'cash_on_delivery',
        ]);
        $this->assertDatabaseCount('cart_items', 0);

        $this->actingAs($customer, 'sanctum')
            ->getJson("/api/customer/orders/{$orderId}")
            ->assertOk()
            ->assertJsonPath('data.order_number', $create->json('data.order_number'))
            ->assertJsonCount(5, 'data.status_steps')
            ->assertJsonPath('data.status_steps.0.key', 'pending')
            ->assertJsonPath('data.items.0.vendor.name', 'Order Test Store');

        $this->actingAs($customer, 'sanctum')
            ->getJson("/api/customer/orders/{$orderId}/status")
            ->assertOk()
            ->assertJsonPath('data.status', 'pending')
            ->assertJsonPath('data.status_label', 'قيد المراجعة');
    }
}
