<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class CustomerAccountApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_customer_can_load_and_update_profile_and_settings(): void
    {
        $this->seed();
        $customer = User::query()->where('email', 'customer@aurexsafe.test')->firstOrFail();

        $this->actingAs($customer, 'sanctum')
            ->getJson('/api/customer/profile')
            ->assertOk()
            ->assertJsonPath('data.user.email', 'customer@aurexsafe.test')
            ->assertJsonPath('data.stats.product_orders', 0)
            ->assertJsonPath('data.settings.language', 'ar');

        $this->actingAs($customer, 'sanctum')
            ->putJson('/api/customer/profile', ['name' => 'عميل محدث'])
            ->assertOk()
            ->assertJsonPath('data.user.name', 'عميل محدث')
            ->assertJsonPath('data.user.phone', '771234567');

        // A session alone must not be able to move the account to a new phone
        // or email: both require an ownership code.
        $this->actingAs($customer, 'sanctum')
            ->putJson('/api/customer/profile', ['phone' => '777888999'])
            ->assertStatus(422)
            ->assertJsonPath('code', 'verification_required')
            ->assertJsonPath('channel', 'phone');

        $this->actingAs($customer, 'sanctum')
            ->putJson('/api/customer/profile', ['email' => 'attacker@example.test'])
            ->assertStatus(422)
            ->assertJsonPath('code', 'verification_required')
            ->assertJsonPath('channel', 'email');

        $this->actingAs($customer, 'sanctum')
            ->putJson('/api/customer/settings', ['language' => 'en', 'theme' => 'dark', 'notification_chat' => true])
            ->assertOk()
            ->assertJsonPath('data.language', 'en')
            ->assertJsonPath('data.theme', 'dark')
            ->assertJsonPath('data.notification_chat', true);

        $token = $customer->createToken('test-device')->plainTextToken;

        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/customer/settings/change-password', ['current_password' => 'password', 'new_password' => 'new-password-123', 'new_password_confirmation' => 'new-password-123'])
            ->assertOk()
            ->assertJsonPath('success', true);

        // The session that changed the password stays valid, the device is
        // not thrown out mid-flow.
        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->getJson('/api/customer/profile')
            ->assertOk()
            ->assertJsonPath('data.user.email', 'customer@aurexsafe.test');
    }

    public function test_customer_can_delete_account_with_password_confirmation(): void
    {
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active', 'password' => 'password']);
        $this->actingAs($customer, 'sanctum')
            ->deleteJson('/api/customer/account', ['password' => 'password'])
            ->assertOk()
            ->assertJsonPath('next_route', 'login');
        $this->assertDatabaseMissing('users', ['id' => $customer->id]);
    }
}
