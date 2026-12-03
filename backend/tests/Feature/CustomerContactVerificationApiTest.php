<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Notification;
use Tests\TestCase;

/**
 * Email / phone changes must be proven, and the API must be honest when the
 * delivery channel is not configured.
 */
class CustomerContactVerificationApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_email_change_requires_the_code_before_it_is_applied(): void
    {
        $this->seed();
        Notification::fake();

        $customer = User::query()->where('email', 'customer@aurexsafe.test')->firstOrFail();

        $request = $this->actingAs($customer, 'sanctum')
            ->postJson('/api/customer/contact-verification', [
                'channel' => 'email',
                'value' => 'new-owner@aurexsafe.test',
                'password' => 'password',
            ])
            ->assertOk()
            ->assertJsonPath('success', true);

        $code = (string) $request->json('debug_code');
        $this->assertNotSame('', $code);

        // Not applied yet.
        $this->assertDatabaseHas('users', ['id' => $customer->id, 'email' => 'customer@aurexsafe.test']);

        $this->actingAs($customer->fresh(), 'sanctum')
            ->postJson('/api/customer/contact-verification/confirm', [
                'channel' => 'email',
                'code' => $code,
            ])
            ->assertOk()
            ->assertJsonPath('success', true);

        $this->assertDatabaseHas('users', ['id' => $customer->id, 'email' => 'new-owner@aurexsafe.test']);
        $this->assertNotNull($customer->fresh()->email_verified_at);
    }

    public function test_wrong_code_is_rejected_and_counted(): void
    {
        $this->seed();
        Notification::fake();

        $customer = User::query()->where('email', 'customer@aurexsafe.test')->firstOrFail();

        $this->actingAs($customer, 'sanctum')
            ->postJson('/api/customer/contact-verification', [
                'channel' => 'email',
                'value' => 'second-owner@aurexsafe.test',
                'password' => 'password',
            ])
            ->assertOk();

        $this->actingAs($customer, 'sanctum')
            ->postJson('/api/customer/contact-verification/confirm', [
                'channel' => 'email',
                'code' => '000000',
            ])
            ->assertStatus(422)
            ->assertJsonPath('code', 'invalid_code');

        $this->assertDatabaseHas('users', ['id' => $customer->id, 'email' => 'customer@aurexsafe.test']);
    }

    public function test_phone_change_states_clearly_when_sms_is_not_configured(): void
    {
        $this->seed();

        config(['services.sms.driver' => '']);
        $customer = User::query()->where('email', 'customer@aurexsafe.test')->firstOrFail();

        $this->actingAs($customer, 'sanctum')
            ->postJson('/api/customer/contact-verification', [
                'channel' => 'phone',
                'value' => '779998887',
                'password' => 'password',
            ])
            ->assertStatus(503)
            ->assertJsonPath('code', 'channel_unavailable');

        $this->assertDatabaseMissing('customer_contact_verifications', [
            'user_id' => $customer->id,
            'channel' => 'phone',
        ]);
    }

    public function test_phone_change_works_with_the_log_sms_driver(): void
    {
        $this->seed();

        config(['services.sms.driver' => 'log']);
        $customer = User::query()->where('email', 'customer@aurexsafe.test')->firstOrFail();

        $request = $this->actingAs($customer, 'sanctum')
            ->postJson('/api/customer/contact-verification', [
                'channel' => 'phone',
                'value' => '779998887',
                'password' => 'password',
            ])
            ->assertOk();

        $this->actingAs($customer, 'sanctum')
            ->postJson('/api/customer/contact-verification/confirm', [
                'channel' => 'phone',
                'code' => (string) $request->json('debug_code'),
            ])
            ->assertOk();

        $this->assertDatabaseHas('users', ['id' => $customer->id, 'phone' => '779998887']);
        $this->assertNotNull($customer->fresh()->phone_verified_at);

        // Once the value is verified, a direct profile update to the same value
        // is a no-op and stays accepted.
        $this->actingAs($customer->fresh(), 'sanctum')
            ->putJson('/api/customer/profile', ['phone' => '779998887', 'name' => 'اسم جديد'])
            ->assertOk()
            ->assertJsonPath('data.user.phone', '779998887');
    }
}
