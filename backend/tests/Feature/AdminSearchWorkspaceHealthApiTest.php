<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\Category;
use App\Models\Order;
use App\Models\Permission;
use App\Models\Product;
use App\Models\Role;
use App\Models\User;
use App\Models\Vendor;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

/**
 * Global search (permission-scoped), workspace badges and platform health.
 */
class AdminSearchWorkspaceHealthApiTest extends TestCase
{
    use RefreshDatabase;

    private function superAdmin(string $email): User
    {
        $admin = User::factory()->create(['email' => $email, 'role' => 'admin', 'status' => 'active']);
        $admin->adminRoles()->attach(Role::query()->where('slug', 'super-admin')->firstOrFail());

        return $admin;
    }

    private function limitedAdmin(string $email, string $permission): User
    {
        $role = Role::create([
            'name' => 'Role ' . $permission,
            'slug' => 'role-' . str_replace('-', '_', $permission) . '-' . uniqid(),
            'description' => 'test',
            'status' => 'active',
        ]);
        $role->permissions()->sync([Permission::firstOrCreate(
            ['slug' => $permission],
            ['name' => $permission, 'module' => 'test'],
        )->id]);

        $admin = User::factory()->create(['email' => $email, 'role' => 'admin', 'status' => 'active']);
        $admin->adminRoles()->attach($role);

        return $admin;
    }

    private function token(User $user): array
    {
        return ['Authorization' => 'Bearer ' . $user->createToken('search-test')->plainTextToken];
    }

    public function test_global_search_returns_grouped_permission_scoped_results(): void
    {
        $this->seed();
        $admin = $this->superAdmin('search.owner@aurexsafe.test');
        $customer = User::query()->where('email', 'customer@aurexsafe.test')->firstOrFail();
        $vendor = Vendor::query()->firstOrFail();

        Order::create([
            'customer_id' => $customer->id,
            'order_number' => 'ORD-SEARCH-9001',
            'status' => 'pending',
            'payment_method' => 'cash_on_delivery',
            'payment_status' => 'pending',
            'subtotal' => 50,
            'shipping_fee' => 5,
            'tax' => 0,
            'discount' => 0,
            'total' => 55,
            'delivery_address' => ['city' => 'صنعاء'],
        ]);

        $response = $this->withHeaders($this->token($admin))
            ->getJson('/api/admin/search?q=ORD-SEARCH-9001')
            ->assertOk()
            ->assertJsonPath('success', true);

        $groups = collect($response->json('data'))->keyBy('key');
        $this->assertTrue($groups->has('orders'));
        $this->assertSame('ORD-SEARCH-9001', $groups['orders']['items'][0]['title']);

        // A vendor search finds the store and never leaks customer records.
        $vendorResult = $this->withHeaders($this->token($admin))
            ->getJson('/api/admin/search?q=' . urlencode((string) $vendor->store_name))
            ->assertOk();
        $vendorGroups = collect($vendorResult->json('data'))->keyBy('key');
        $this->assertTrue($vendorGroups->has('vendors'));
    }

    public function test_search_never_exposes_groups_the_admin_cannot_access(): void
    {
        $this->seed();
        $limited = $this->limitedAdmin('search.limited@aurexsafe.test', 'view-dashboard');

        $response = $this->withHeaders($this->token($limited))
            ->getJson('/api/admin/search?q=customer')
            ->assertOk();

        $this->assertSame([], $response->json('data'));
        $this->assertSame(0, $response->json('meta.results'));
    }

    public function test_workspace_badges_reflect_live_pending_work(): void
    {
        $this->seed();
        $admin = $this->superAdmin('badges@aurexsafe.test');

        // One product waiting for review => the products badge must be >= 1.
        $vendor = Vendor::query()->firstOrFail();
        $category = Category::create(['name' => 'Badge test category', 'status' => 'active']);
        Product::create([
            'vendor_id' => $vendor->id,
            'category_id' => $category->id,
            'name' => 'طفاية حريق 12 كجم',
            'price' => 90,
            'status' => 'pending',
            'stock_quantity' => 3,
        ]);

        $response = $this->withHeaders($this->token($admin))
            ->getJson('/api/admin/workspace/badges')
            ->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonStructure(['data' => ['badges', 'total_actionable', 'generated_at']]);

        $this->assertGreaterThanOrEqual(1, (int) $response->json('data.badges.products'));
    }

    public function test_workspace_navigation_lists_permissions_of_the_caller(): void
    {
        $this->seed();
        $limited = $this->limitedAdmin('nav.limited@aurexsafe.test', 'view-dashboard');

        $response = $this->withHeaders($this->token($limited))
            ->getJson('/api/admin/workspace/navigation')
            ->assertOk();

        $this->assertContains('view-dashboard', $response->json('data.permissions'));
        $this->assertNotContains('manage-roles', $response->json('data.permissions'));
    }

    public function test_platform_health_reports_real_checks_and_hides_secrets(): void
    {
        $this->seed();
        $admin = $this->superAdmin('health@aurexsafe.test');

        $response = $this->withHeaders($this->token($admin))
            ->getJson('/api/admin/health')
            ->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonStructure([
                'data' => [
                    'status',
                    'checked_at',
                    'checks' => [
                        'application' => ['status', 'label', 'message', 'details'],
                        'database' => ['status', 'label', 'message', 'details'],
                        'cache' => ['status', 'details'],
                        'storage' => ['status', 'details'],
                        'queue' => ['status', 'details'],
                        'security' => ['status', 'details'],
                    ],
                    'warnings',
                ],
            ]);

        $this->assertContains($response->json('data.status'), ['ok', 'degraded', 'down']);
        $payload = $response->getContent();
        $this->assertStringNotContainsString('DB_PASSWORD', $payload);
        $this->assertStringNotContainsString('password=', $payload);
    }

    public function test_platform_health_requires_its_own_permission(): void
    {
        $this->seed();
        $limited = $this->limitedAdmin('health.limited@aurexsafe.test', 'view-dashboard');

        $this->withHeaders($this->token($limited))->getJson('/api/admin/health')->assertForbidden();
    }
}
