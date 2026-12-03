<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\Category;
use App\Models\Product;
use App\Models\User;
use App\Models\Vendor;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class CustomerProductCartApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_customer_can_view_product_and_add_update_remove_cart_item(): void
    {
        $customer = User::factory()->create([
            'role' => 'customer',
            'status' => 'active',
        ]);
        $vendorUser = User::factory()->create([
            'role' => 'vendor',
            'status' => 'active',
        ]);
        $vendor = Vendor::create([
            'user_id' => $vendorUser->id,
            'store_name' => 'Cart Test Store',
            'status' => 'active',
        ]);
        $category = Category::create([
            'name' => 'Cart Safety',
            'icon' => 'security',
            'status' => 'active',
        ]);
        $product = Product::create([
            'vendor_id' => $vendor->id,
            'category_id' => $category->id,
            'name' => 'Cart Test Product',
            'description' => 'Product used by the cart feature test.',
            'price' => 45,
            'currency' => 'SAR',
            'image_url' => 'https://placehold.co/100',
            'images' => ['https://placehold.co/100'],
            'specifications' => ['Capacity' => '6 KG'],
            'sku' => 'CART-TEST-01',
            'stock_quantity' => 5,
            'status' => 'approved',
        ]);

        $this->actingAs($customer, 'sanctum')
            ->getJson("/api/customer/products/{$product->id}")
            ->assertOk()
            ->assertJsonPath('data.product.name', 'Cart Test Product')
            ->assertJsonPath('data.product.in_stock', true);

        $add = $this->actingAs($customer, 'sanctum')
            ->postJson('/api/customer/cart', ['product_id' => $product->id, 'quantity' => 2])
            ->assertOk()
            ->assertJsonPath('data.item_count', 2);

        $cartItemId = $add->json('data.items.0.id');
        $this->assertNotEmpty($cartItemId);

        $this->actingAs($customer, 'sanctum')
            ->putJson("/api/customer/cart/{$cartItemId}", ['quantity' => 3])
            ->assertOk()
            ->assertJsonPath('data.items.0.quantity', 3);

        $this->actingAs($customer, 'sanctum')
            ->deleteJson("/api/customer/cart/{$cartItemId}")
            ->assertOk()
            ->assertJsonPath('data.item_count', 0);
    }

    public function test_cart_rejects_quantity_above_available_stock(): void
    {
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $vendorUser = User::factory()->create(['role' => 'vendor', 'status' => 'active']);
        $vendor = Vendor::create(['user_id' => $vendorUser->id, 'store_name' => 'Stock Store', 'status' => 'active']);
        $category = Category::create(['name' => 'Stock Category', 'status' => 'active']);
        $product = Product::create([
            'vendor_id' => $vendor->id,
            'category_id' => $category->id,
            'name' => 'Low Stock Product',
            'price' => 10,
            'currency' => 'SAR',
            'stock_quantity' => 1,
            'status' => 'approved',
        ]);

        $this->actingAs($customer, 'sanctum')
            ->postJson('/api/customer/cart', ['product_id' => $product->id, 'quantity' => 2])
            ->assertStatus(422)
            ->assertJsonPath('success', false);
    }
}
