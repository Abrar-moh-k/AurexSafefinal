<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\Role;
use App\Models\User;
use App\Models\Vendor;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Tests\TestCase;

class AdminUsersVendorsApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_admin_can_filter_users_and_update_customer_status(): void
    {
        $this->seed();
        $admin = User::query()->where('email', 'admin@aurexsafe.test')->firstOrFail();
        $customer = User::factory()->create(['name' => 'Test Customer', 'email' => 'test-customer@local.test', 'role' => 'customer', 'status' => 'active']);
        $token = $admin->createToken('users-test')->plainTextToken;

        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->getJson('/api/admin/users?search=Test%20Customer&role=customer')
            ->assertOk()
            ->assertJsonPath('data.0.name', 'Test Customer')
            ->assertJsonPath('meta.total', 1);

        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->putJson('/api/admin/users/' . $customer->id . '/status', ['status' => 'suspended', 'reason' => 'مراجعة أمنية'])
            ->assertOk()
            ->assertJsonPath('data.status', 'suspended');

        $this->assertDatabaseHas('activity_logs', ['action' => 'admin.user.status_updated', 'subject_id' => $customer->id]);
    }

    public function test_admin_can_approve_reject_suspend_and_reactivate_vendor(): void
    {
        $this->seed();
        $admin = User::query()->where('email', 'admin@aurexsafe.test')->firstOrFail();
        $vendorUser = User::factory()->create(['name' => 'Pending Vendor', 'email' => 'pending-vendor@local.test', 'password' => Hash::make('password'), 'role' => 'vendor', 'status' => 'pending']);
        $vendor = Vendor::create(['user_id' => $vendorUser->id, 'store_name' => 'Pending Store', 'status' => 'pending']);
        $token = $admin->createToken('vendors-test')->plainTextToken;

        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->getJson('/api/admin/vendors?status=pending')
            ->assertOk()
            ->assertJsonPath('data.0.store_name', 'Pending Store');

        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/admin/vendors/' . $vendor->id . '/approve')
            ->assertOk()
            ->assertJsonPath('data.status', 'active');
        $this->assertDatabaseHas('vendor_notifications', ['vendor_id' => $vendor->id, 'type' => 'account']);
        $this->assertDatabaseHas('users', ['id' => $vendorUser->id, 'status' => 'active']);

        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/admin/vendors/' . $vendor->id . '/suspend', ['reason' => 'مخالفة سياسة المنصة'])
            ->assertOk()
            ->assertJsonPath('data.status', 'suspended');

        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/admin/vendors/' . $vendor->id . '/reactivate')
            ->assertOk()
            ->assertJsonPath('data.status', 'active');

        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/admin/vendors/' . $vendor->id . '/reject', ['reason' => 'بيانات الاعتماد غير مكتملة'])
            ->assertOk()
            ->assertJsonPath('data.status', 'rejected');
    }

    public function test_moderator_permission_does_not_allow_vendor_listing_without_manage_permission(): void
    {
        $this->seed();
        $moderator = User::factory()->create(['role' => 'admin', 'status' => 'active']);
        $role = Role::query()->where('slug', 'moderator')->firstOrFail();
        $moderator->adminRoles()->attach($role);
        $token = $moderator->createToken('moderator-test')->plainTextToken;

        $this->withHeader('Authorization', 'Bearer ' . $token)->getJson('/api/admin/vendors')->assertForbidden();
    }
}
