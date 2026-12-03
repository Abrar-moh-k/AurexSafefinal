<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\Permission;
use App\Models\Role;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Tests\TestCase;

class AdminAuthApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_admin_can_login_load_profile_and_logout(): void
    {
        $admin = User::factory()->create(['name' => 'Super Admin', 'email' => 'admin@test.local', 'password' => Hash::make('password'), 'role' => 'admin', 'status' => 'active']);
        $role = Role::create(['name' => 'Super Admin', 'slug' => 'super-admin', 'description' => 'Full access.', 'status' => 'active']);
        $admin->adminRoles()->attach($role);

        $login = $this->postJson('/api/admin/login', ['email' => 'admin@test.local', 'password' => 'password'])
            ->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonPath('user.role', 'admin')
            ->assertJsonPath('roles.0', 'Super Admin');
        $token = $login->json('token');

        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->getJson('/api/admin/me')
            ->assertOk()
            ->assertJsonPath('user.email', 'admin@test.local');

        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/admin/logout')
            ->assertOk();

        $this->assertDatabaseHas('activity_logs', ['user_id' => $admin->id, 'action' => 'admin.login']);
        $this->assertDatabaseHas('activity_logs', ['user_id' => $admin->id, 'action' => 'admin.logout']);
    }

    public function test_customer_cannot_access_admin_api_and_permission_is_role_based(): void
    {
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $this->actingAs($customer, 'sanctum')->getJson('/api/admin/me')->assertForbidden();

        $moderator = User::factory()->create(['role' => 'admin', 'status' => 'active']);
        $role = Role::create(['name' => 'Moderator', 'slug' => 'moderator', 'description' => 'Content review.', 'status' => 'active']);
        $permission = Permission::create(['name' => 'اعتماد التجار', 'slug' => 'approve-vendors', 'module' => 'vendors']);
        $role->permissions()->attach($permission);
        $moderator->adminRoles()->attach($role);

        $this->assertTrue($moderator->fresh()->hasAdminPermission('approve-vendors'));
        $this->assertFalse($moderator->fresh()->hasAdminPermission('manage-settings'));
    }
}
