<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\Permission;
use App\Models\Role;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Tests\TestCase;

class AdminSystemApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_admin_can_read_notifications_reports_settings_and_roles(): void
    {
        $this->seed();
        $admin = User::query()->where('email', 'admin@aurexsafe.test')->firstOrFail();
        DB::table('admin_notifications')->insert(['title' => 'تقرير جديد', 'body' => 'تم تجهيز التقرير.', 'type' => 'system', 'created_at' => now(), 'updated_at' => now()]);
        $token = $admin->createToken('admin-system-test')->plainTextToken;
        $headers = ['Authorization' => 'Bearer ' . $token];

        $this->withHeaders($headers)->getJson('/api/admin/notifications?unread_only=1')->assertOk()->assertJsonPath('data.0.title', 'تقرير جديد')->assertJsonPath('stats.unread', 1);
        $this->withHeaders($headers)->postJson('/api/admin/notifications/read-all')->assertOk();
        $this->assertDatabaseHas('admin_notifications', ['title' => 'تقرير جديد']);

        $this->withHeaders($headers)->getJson('/api/admin/reports?period=all')->assertOk()->assertJsonStructure(['data' => ['summary', 'top_vendors', 'top_products', 'complaints']]);

        $this->withHeaders($headers)->getJson('/api/admin/settings')->assertOk()->assertJsonFragment(['key' => 'site_name']);
        $this->withHeaders($headers)->putJson('/api/admin/settings', ['settings' => ['site_name' => 'AurexSafe Test', 'maintenance_mode' => true]])->assertOk();
        $this->assertDatabaseHas('system_settings', ['key' => 'site_name', 'value' => 'AurexSafe Test']);
        $this->assertDatabaseHas('system_settings', ['key' => 'maintenance_mode', 'value' => 'true']);

        $response = $this->withHeaders($headers)->getJson('/api/admin/roles')->assertOk();
        $role = Role::query()->where('slug', 'admin')->firstOrFail();
        $permission = Permission::query()->where('slug', 'manage-orders')->firstOrFail();
        $this->withHeaders($headers)->putJson('/api/admin/roles/' . $role->id . '/permissions', ['permission_ids' => [$permission->id]])->assertOk()->assertJsonPath('data.slug', 'admin');
        $this->assertDatabaseHas('permission_role', ['role_id' => $role->id, 'permission_id' => $permission->id]);
        $response->assertJsonStructure(['data' => ['roles', 'permissions']]);
    }

    public function test_moderator_cannot_access_system_settings_or_roles(): void
    {
        $this->seed();
        $moderator = User::factory()->create(['role' => 'admin', 'status' => 'active']);
        $moderator->adminRoles()->attach(Role::query()->where('slug', 'moderator')->firstOrFail());
        $token = $moderator->createToken('moderator-system-test')->plainTextToken;
        $headers = ['Authorization' => 'Bearer ' . $token];
        $this->withHeaders($headers)->getJson('/api/admin/settings')->assertForbidden();
        $this->withHeaders($headers)->getJson('/api/admin/roles')->assertForbidden();
        $this->withHeaders($headers)->getJson('/api/admin/reports')->assertOk();
    }

    public function test_super_admin_role_permissions_are_locked(): void
    {
        $this->seed();
        $admin = User::query()->where('email', 'admin@aurexsafe.test')->firstOrFail();
        $role = Role::query()->where('slug', 'super-admin')->firstOrFail();
        $permission = Permission::query()->firstOrFail();
        $token = $admin->createToken('super-admin-lock-test')->plainTextToken;
        $this->withHeader('Authorization', 'Bearer ' . $token)->putJson('/api/admin/roles/' . $role->id . '/permissions', ['permission_ids' => [$permission->id]])->assertStatus(422);
    }

    public function test_admin_with_manage_roles_but_without_super_admin_cannot_mutate_role_permissions(): void
    {
        $this->seed();
        $limitedAdmin = User::factory()->create(['role' => 'admin', 'status' => 'active']);
        $role = Role::query()->where('slug', 'admin')->firstOrFail();
        $manageRoles = Permission::query()->where('slug', 'manage-roles')->firstOrFail();
        $limitedAdminRole = Role::query()->create(['slug' => 'limited-role', 'name' => 'Limited Role', 'description' => 'Security test role', 'status' => 'active']);
        $limitedAdminRole->permissions()->attach($manageRoles);
        $limitedAdmin->adminRoles()->attach($limitedAdminRole);
        $permission = Permission::query()->where('slug', 'manage-orders')->firstOrFail();
        $token = $limitedAdmin->createToken('limited-admin-role-test')->plainTextToken;

        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->putJson('/api/admin/roles/' . $role->id . '/permissions', ['permission_ids' => [$permission->id]])
            ->assertForbidden();
    }
}
