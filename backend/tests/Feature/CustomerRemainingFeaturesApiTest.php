<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\Category;
use App\Models\Order;
use App\Models\Product;
use App\Models\Service;
use App\Models\User;
use App\Models\Vendor;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class CustomerRemainingFeaturesApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_customer_can_manage_favorites_addresses_lists_and_cash_payment(): void
    {
        [$customer, $product, $service] = $this->catalog();
        $location = app(\App\Services\VendorInventoryService::class)->ensureDefaultLocation($product->vendor);
        \App\Models\InventoryStock::create(['location_id' => $location->id, 'product_id' => $product->id, 'available_quantity' => $product->stock_quantity]);

        $this->actingAs($customer, 'sanctum')
            ->postJson('/api/customer/favorites/toggle', ['type' => 'product', 'id' => $product->id])
            ->assertCreated()
            ->assertJsonPath('is_favorite', true);

        $device = $this->actingAs($customer, 'sanctum')
            ->postJson('/api/customer/devices', ['platform' => 'android', 'push_token' => 'push-token-feature-test'])
            ->assertOk()
            ->assertJsonPath('data.platform', 'android');

        $this->actingAs($customer, 'sanctum')
            ->putJson('/api/customer/devices/' . $device->json('data.id') . '/revoke')
            ->assertOk();

        $this->actingAs($customer, 'sanctum')
            ->getJson('/api/customer/favorites?type=product')
            ->assertOk()
            ->assertJsonPath('data.0.type', 'product')
            ->assertJsonPath('data.0.item.name', $product->name);

        $address = $this->actingAs($customer, 'sanctum')
            ->postJson('/api/customer/addresses', ['label' => 'المنزل', 'governorate' => 'صنعاء', 'city' => 'السبعين', 'district' => 'الزراعة', 'street' => 'شارع الأمن', 'details' => 'بجوار المدرسة', 'is_default' => true])
            ->assertCreated()
            ->assertJsonPath('data.is_default', true);

        $this->actingAs($customer, 'sanctum')
            ->putJson('/api/customer/addresses/' . $address->json('data.id') . '/default')
            ->assertOk()
            ->assertJsonPath('data.is_default', true);

        $this->actingAs($customer, 'sanctum')
            ->postJson('/api/customer/cart', ['product_id' => $product->id, 'quantity' => 1])
            ->assertOk();

        $order = $this->actingAs($customer, 'sanctum')
            ->postJson('/api/customer/orders', ['delivery_address' => ['governorate' => 'صنعاء', 'city' => 'السبعين', 'district' => 'الزراعة', 'street' => 'شارع الأمن'], 'payment_method' => 'cash_on_delivery'])
            ->assertCreated();
        $orderId = (int) $order->json('data.id');

        $this->actingAs($customer, 'sanctum')
            ->getJson('/api/customer/orders')
            ->assertOk()
            ->assertJsonPath('data.0.id', $orderId);

        $this->actingAs($customer, 'sanctum')
            ->postJson("/api/customer/orders/{$orderId}/payments/intent", ['provider' => 'cash_on_delivery', 'idempotency_key' => 'test-payment-' . $orderId])
            ->assertOk()
            ->assertJsonPath('data.status', 'pending');

        $this->actingAs($customer, 'sanctum')
            ->getJson("/api/customer/orders/{$orderId}/payment")
            ->assertOk()
            ->assertJsonPath('data.order_id', $orderId);

        $request = $this->actingAs($customer, 'sanctum')
            ->postJson('/api/customer/service-requests', ['service_id' => $service->id, 'request_details' => 'أحتاج الخدمة في الفرع الرئيسي.'])
            ->assertCreated();
        $requestId = (int) $request->json('data.id');

        $this->actingAs($customer, 'sanctum')
            ->getJson('/api/customer/service-requests')
            ->assertOk()
            ->assertJsonPath('data.0.id', $requestId);
    }

    public function test_customer_can_review_a_delivered_product_once(): void
    {
        [$customer, $product] = $this->catalog();
        $order = Order::query()->create(['customer_id' => $customer->id, 'order_number' => 'ORD-REVIEW-01', 'status' => 'delivered', 'payment_method' => 'cash_on_delivery', 'payment_status' => 'paid', 'subtotal' => 100, 'shipping_fee' => 20, 'tax' => 15, 'discount' => 0, 'total' => 135, 'delivery_address' => ['city' => 'السبعين'], 'placed_at' => now(), 'delivered_at' => now()]);
        $order->items()->create(['product_id' => $product->id, 'vendor_id' => $product->vendor_id, 'product_name' => $product->name, 'unit_price' => $product->price, 'quantity' => 1, 'line_total' => $product->price, 'image_url' => $product->image_url]);

        $this->actingAs($customer, 'sanctum')
            ->postJson('/api/customer/reviews', ['type' => 'product', 'item_id' => $product->id, 'order_id' => $order->id, 'rating' => 5, 'title' => 'ممتاز', 'body' => 'منتج موثوق وتجربة جيدة.'])
            ->assertCreated()
            ->assertJsonPath('data.rating', 5);

        $this->getJson("/api/products/{$product->id}/reviews")
            ->assertOk()
            ->assertJsonPath('data.0.rating', 5);

        $this->actingAs($customer, 'sanctum')
            ->getJson('/api/customer/review-eligibility?type=product&item_id=' . $product->id . '&order_id=' . $order->id)
            ->assertOk()
            ->assertJsonPath('data.eligible', false);
    }

    private function catalog(): array
    {
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active', 'phone' => '77' . random_int(1000000, 9999999)]);
        $vendorUser = User::factory()->create(['role' => 'vendor', 'status' => 'active', 'phone' => '78' . random_int(1000000, 9999999)]);
        $vendor = Vendor::create(['user_id' => $vendorUser->id, 'store_name' => 'Feature Test Store', 'status' => 'active']);
        $category = Category::create(['name' => 'Feature Test Category', 'icon' => 'security', 'status' => 'active']);
        $product = Product::create(['vendor_id' => $vendor->id, 'category_id' => $category->id, 'name' => 'Feature Test Product', 'description' => 'Product for remaining feature tests.', 'price' => 100, 'currency' => 'SAR', 'image_url' => 'https://placehold.co/100', 'images' => ['https://placehold.co/100'], 'sku' => 'FEATURE-' . random_int(1000, 9999), 'stock_quantity' => 10, 'status' => 'approved']);
        $service = Service::create(['vendor_id' => $vendor->id, 'category_id' => $category->id, 'name' => 'Feature Test Service', 'description' => 'Service for remaining feature tests.', 'price' => 200, 'price_unit' => 'per service', 'currency' => 'SAR', 'image_url' => 'https://placehold.co/100', 'images' => [], 'inclusions' => [], 'coverage_areas' => ['صنعاء'], 'available_time_slots' => ['10:00'], 'availability_status' => 'available', 'status' => 'approved']);
        return [$customer, $product, $service];
    }
}
