<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\Category;
use App\Models\Product;
use App\Models\Service;
use App\Models\User;
use App\Models\Vendor;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class CustomerBrowseApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_customer_home_returns_dynamic_marketplace_payload(): void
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
            'store_name' => 'Test Safety Store',
            'status' => 'active',
        ]);
        $category = Category::create([
            'name' => 'Fire Safety',
            'icon' => 'local_fire_department',
            'status' => 'active',
        ]);
        Product::create([
            'vendor_id' => $vendor->id,
            'category_id' => $category->id,
            'name' => 'Test Extinguisher',
            'price' => 45,
            'currency' => 'SAR',
            'status' => 'approved',
        ]);
        Service::create([
            'vendor_id' => $vendor->id,
            'category_id' => $category->id,
            'name' => 'Test Inspection',
            'price' => 120,
            'currency' => 'SAR',
            'status' => 'approved',
        ]);

        $response = $this->actingAs($customer, 'sanctum')->getJson('/api/customer/home');

        $response->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonCount(1, 'data.categories')
            ->assertJsonCount(1, 'data.featured_products')
            ->assertJsonCount(1, 'data.featured_services');
    }

    public function test_customer_search_filters_approved_products_and_services(): void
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
            'store_name' => 'Search Store',
            'status' => 'active',
        ]);
        $category = Category::create([
            'name' => 'CCTV',
            'icon' => 'videocam',
            'status' => 'active',
        ]);
        Product::create([
            'vendor_id' => $vendor->id,
            'category_id' => $category->id,
            'name' => 'Hikvision Search Camera',
            'price' => 68,
            'status' => 'approved',
        ]);
        Product::create([
            'vendor_id' => $vendor->id,
            'category_id' => $category->id,
            'name' => 'Pending Search Camera',
            'price' => 68,
            'status' => 'pending',
        ]);

        $response = $this->actingAs($customer, 'sanctum')
            ->getJson('/api/customer/search?q=Hikvision&type=product');

        $response->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.name', 'Hikvision Search Camera');
    }
}
