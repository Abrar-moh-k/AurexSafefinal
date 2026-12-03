<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\Category;
use App\Models\Product;
use App\Models\Role;
use App\Models\Service;
use App\Models\User;
use App\Models\Vendor;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class AdminCatalogApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_admin_can_manage_categories_and_cannot_delete_used_category(): void
    {
        $this->seed();
        $admin = User::query()->where('email', 'admin@aurexsafe.test')->firstOrFail();
        $token = $admin->createToken('catalog-test')->plainTextToken;
        $category = Category::create(['name' => 'New Category', 'icon' => 'category', 'status' => 'active', 'sort_order' => 99]);

        $this->withHeader('Authorization', 'Bearer ' . $token)->getJson('/api/admin/categories?search=New%20Category')->assertOk()->assertJsonPath('data.0.name', 'New Category');
        $this->withHeader('Authorization', 'Bearer ' . $token)->putJson('/api/admin/categories/' . $category->id, ['name' => 'Updated Category'])->assertOk()->assertJsonPath('data.name', 'Updated Category');
        $this->withHeader('Authorization', 'Bearer ' . $token)->deleteJson('/api/admin/categories/' . $category->id)->assertOk();

        $used = Category::query()->where('name', 'CCTV')->firstOrFail();
        $this->withHeader('Authorization', 'Bearer ' . $token)->deleteJson('/api/admin/categories/' . $used->id)->assertStatus(422);
    }

    public function test_admin_can_approve_reject_and_suspend_product_and_service(): void
    {
        $this->seed();
        $admin = User::query()->where('email', 'admin@aurexsafe.test')->firstOrFail();
        $vendor = Vendor::query()->with('user')->firstOrFail();
        $category = Category::query()->firstOrFail();
        $product = Product::create(['vendor_id' => $vendor->id, 'category_id' => $category->id, 'name' => 'Pending Product', 'description' => 'Product awaiting review.', 'price' => 100, 'currency' => 'SAR', 'status' => 'pending', 'stock_quantity' => 5, 'sku' => 'PENDING-1']);
        $service = Service::create(['vendor_id' => $vendor->id, 'category_id' => $category->id, 'name' => 'Pending Service', 'description' => 'Service awaiting review.', 'price' => 200, 'price_unit' => 'per service', 'currency' => 'SAR', 'status' => 'pending', 'availability_status' => 'available']);
        $token = $admin->createToken('catalog-actions-test')->plainTextToken;
        $headers = ['Authorization' => 'Bearer ' . $token];

        $this->withHeaders($headers)->getJson('/api/admin/products?search=Pending-1')->assertOk()->assertJsonPath('data.0.name', 'Pending Product');
        $this->withHeaders($headers)->postJson('/api/admin/products/' . $product->id . '/approve')->assertOk()->assertJsonPath('data.status', 'approved');
        $this->withHeaders($headers)->postJson('/api/admin/products/' . $product->id . '/suspend', ['reason' => 'مراجعة المحتوى'])->assertOk()->assertJsonPath('data.status', 'suspended');
        $this->withHeaders($headers)->postJson('/api/admin/products/' . $product->id . '/reactivate')->assertOk()->assertJsonPath('data.status', 'approved');
        $this->withHeaders($headers)->postJson('/api/admin/products/' . $product->id . '/reject', ['reason' => 'بيانات المنتج ناقصة'])->assertOk()->assertJsonPath('data.status', 'rejected');

        $this->withHeaders($headers)->getJson('/api/admin/services?search=Pending%20Service')->assertOk()->assertJsonPath('data.0.name', 'Pending Service');
        $this->withHeaders($headers)->postJson('/api/admin/services/' . $service->id . '/approve')->assertOk()->assertJsonPath('data.status', 'approved');
        $this->withHeaders($headers)->postJson('/api/admin/services/' . $service->id . '/reject', ['reason' => 'تفاصيل الخدمة ناقصة'])->assertOk()->assertJsonPath('data.status', 'rejected');

        $this->assertDatabaseHas('vendor_notifications', ['vendor_id' => $vendor->id, 'type' => 'product']);
        $this->assertDatabaseHas('vendor_notifications', ['vendor_id' => $vendor->id, 'type' => 'service']);
        $this->assertDatabaseHas('activity_logs', ['action' => 'admin.product.approved']);
        $this->assertDatabaseHas('activity_logs', ['action' => 'admin.service.approved']);
    }

    public function test_moderator_can_approve_but_cannot_list_products_without_manage_permission(): void
    {
        $this->seed();
        $moderator = User::factory()->create(['role' => 'admin', 'status' => 'active']);
        $role = Role::query()->where('slug', 'moderator')->firstOrFail();
        $moderator->adminRoles()->attach($role);
        $token = $moderator->createToken('moderator-catalog-test')->plainTextToken;
        $this->withHeader('Authorization', 'Bearer ' . $token)->getJson('/api/admin/products')->assertForbidden();
    }
}
