<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\Role;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class AdminMarketingApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_content_manager_can_manage_coupons_and_banners(): void
    {
        $this->seed();
        $manager = User::factory()->create(['role' => 'admin', 'status' => 'active']);
        $manager->adminRoles()->attach(Role::query()->where('slug', 'content-manager')->firstOrFail());
        $token = $manager->createToken('content-manager-test')->plainTextToken;
        $headers = ['Authorization' => 'Bearer ' . $token];
        $this->withHeaders($headers)->postJson('/api/admin/coupons', ['code' => 'SAFE10', 'discount_type' => 'percentage', 'discount_value' => 10])->assertCreated()->assertJsonPath('data.code', 'SAFE10');
        $this->withHeaders($headers)->postJson('/api/admin/banners', ['title' => 'عرض السلامة', 'image_url' => 'https://example.com/banner.jpg', 'status' => 'active'])->assertCreated()->assertJsonPath('data.title', 'عرض السلامة');
        $this->withHeaders($headers)->getJson('/api/admin/coupons')->assertOk();
        $this->withHeaders($headers)->getJson('/api/admin/banners')->assertOk();
    }

    public function test_finance_role_cannot_manage_marketing(): void
    {
        $this->seed();
        $finance = User::factory()->create(['role' => 'admin', 'status' => 'active']);
        $finance->adminRoles()->attach(Role::query()->where('slug', 'finance')->firstOrFail());
        $token = $finance->createToken('finance-content-test')->plainTextToken;
        $this->withHeader('Authorization', 'Bearer ' . $token)->getJson('/api/admin/coupons')->assertForbidden();
        $this->withHeader('Authorization', 'Bearer ' . $token)->getJson('/api/admin/banners')->assertForbidden();
    }
}
