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

/**
 * Exercises the customer marketplace search filter surface end-to-end:
 * hierarchical section/sub-category scoping, brand, city, verified-vendor,
 * bestseller, offers, and min-vendor-rating filters across products, services,
 * and vendors.
 */
class MarketplaceSearchFiltersTest extends TestCase
{
    use RefreshDatabase;

    private function seedMarketplace(): array
    {
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);

        $verifiedVendorUser = User::factory()->create(['role' => 'vendor', 'status' => 'active']);
        $verifiedVendor = Vendor::create([
            'user_id' => $verifiedVendorUser->id,
            'store_name' => 'Verified Fire Store',
            'status' => 'active',
            'city' => 'Riyadh',
            'email_verified_at' => now(),
            'phone_verified_at' => now(),
        ]);

        $unverifiedVendorUser = User::factory()->create(['role' => 'vendor', 'status' => 'active']);
        $unverifiedVendor = Vendor::create([
            'user_id' => $unverifiedVendorUser->id,
            'store_name' => 'Unverified Store',
            'status' => 'active',
            'city' => 'Jeddah',
        ]);

        $section = Category::create([
            'name' => 'Security',
            'name_en' => 'Security',
            'category_type' => 'section',
            'icon' => 'security',
            'status' => 'active',
        ]);
        $category = Category::create([
            'name' => 'CCTV',
            'name_en' => 'CCTV',
            'category_type' => 'category',
            'parent_id' => $section->id,
            'icon' => 'videocam',
            'status' => 'active',
        ]);

        Product::create([
            'vendor_id' => $verifiedVendor->id,
            'category_id' => $category->id,
            'name' => 'Pro Camera',
            'brand' => 'Hikvision',
            'price' => 100,
            'is_best_seller' => true,
            'is_promotion_active' => true,
            'status' => 'approved',
        ]);
        Product::create([
            'vendor_id' => $unverifiedVendor->id,
            'category_id' => $category->id,
            'name' => 'Budget Camera',
            'brand' => 'Dahua',
            'price' => 50,
            'is_best_seller' => false,
            'is_promotion_active' => false,
            'status' => 'approved',
        ]);
        Service::create([
            'vendor_id' => $verifiedVendor->id,
            'category_id' => $category->id,
            'name' => 'Install Pro',
            'price' => 200,
            'status' => 'approved',
        ]);

        return [$customer, $section, $category, $verifiedVendor, $unverifiedVendor];
    }

    public function test_brand_filter_scopes_products(): void
    {
        [$customer] = $this->seedMarketplace();

        $this->actingAs($customer, 'sanctum')
            ->getJson('/api/customer/search?type=product&brand=Hikvision')
            ->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.name', 'Pro Camera');
    }

    public function test_city_filter_scopes_by_vendor_city(): void
    {
        [$customer] = $this->seedMarketplace();

        $this->actingAs($customer, 'sanctum')
            ->getJson('/api/customer/search?type=product&city=Jeddah')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.name', 'Budget Camera');
    }

    public function test_verified_vendor_filter_excludes_unverified(): void
    {
        [$customer] = $this->seedMarketplace();

        $this->actingAs($customer, 'sanctum')
            ->getJson('/api/customer/search?type=product&verified_vendor=1')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.name', 'Pro Camera');
    }

    public function test_bestseller_and_offers_filters(): void
    {
        [$customer] = $this->seedMarketplace();

        $this->actingAs($customer, 'sanctum')
            ->getJson('/api/customer/search?type=product&bestseller=1')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.name', 'Pro Camera');

        $this->actingAs($customer, 'sanctum')
            ->getJson('/api/customer/search?type=product&offers=1')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.name', 'Pro Camera');
    }

    public function test_section_id_filter_scopes_hierarchical_category(): void
    {
        [$customer, $section] = $this->seedMarketplace();

        $this->actingAs($customer, 'sanctum')
            ->getJson('/api/customer/search?type=product&section_id=' . $section->id)
            ->assertOk()
            ->assertJsonCount(2, 'data');
    }

    public function test_min_vendor_rating_filter_excludes_low_rated_vendors(): void
    {
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $vendorUser = User::factory()->create(['role' => 'vendor', 'status' => 'active']);
        $vendor = Vendor::create([
            'user_id' => $vendorUser->id,
            'store_name' => 'Rated Store',
            'status' => 'active',
        ]);
        $category = Category::create(['name' => 'General', 'icon' => 'category', 'status' => 'active']);
        Product::create([
            'vendor_id' => $vendor->id,
            'category_id' => $category->id,
            'name' => 'Rated Product',
            'price' => 10,
            'status' => 'approved',
        ]);

        // No reviews yet, so the correlated rating subquery excludes it at 4.0+.
        $this->actingAs($customer, 'sanctum')
            ->getJson('/api/customer/search?type=product&min_vendor_rating=4')
            ->assertOk()
            ->assertJsonCount(0, 'data');
    }

    public function test_service_search_returns_services(): void
    {
        [$customer] = $this->seedMarketplace();

        $this->actingAs($customer, 'sanctum')
            ->getJson('/api/customer/search?type=service&q=Install')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.name', 'Install Pro');
    }
}
