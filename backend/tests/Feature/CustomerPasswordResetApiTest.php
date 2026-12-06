<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Notification;
use Illuminate\Support\Facades\Password;
use Tests\TestCase;

class CustomerPasswordResetApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_forgot_password_has_same_response_for_existing_and_unknown_email(): void
    {
        $this->seed();
        Notification::fake();
        User::factory()->create([
            'email' => 'customer-reset@example.com',
            'role' => 'customer',
            'status' => 'active',
        ]);

        $known = $this->postJson('/api/customer/forgot-password', ['email' => 'customer-reset@example.com']);
        $unknown = $this->postJson('/api/customer/forgot-password', ['email' => 'nobody@example.com']);

        $known->assertOk();
        $unknown->assertOk();
        $this->assertSame($known->json('message'), $unknown->json('message'));
        $this->assertStringNotContainsString('customer-reset@example.com', $known->getContent());
    }

    public function test_reset_password_is_one_time_and_revokes_existing_sanctum_tokens(): void
    {
        $this->seed();
        $user = User::factory()->create([
            'email' => 'customer-reset-flow@example.com',
            'role' => 'customer',
            'status' => 'active',
            'password' => 'OldPassword123!',
        ]);
        $oldToken = $user->createToken('old-device')->plainTextToken;
        $resetToken = Password::broker()->createToken($user);

        $this->postJson('/api/customer/reset-password', [
            'email' => $user->email,
            'token' => $resetToken,
            'new_password' => 'NewPassword123!',
            'confirm_password' => 'NewPassword123!',
        ])->assertOk();

        $this->assertTrue(Hash::check('NewPassword123!', $user->refresh()->password));
        $this->withHeader('Authorization', 'Bearer ' . $oldToken)
            ->getJson('/api/customer/auth/check')
            ->assertUnauthorized();
        $this->postJson('/api/customer/reset-password', [
            'email' => $user->email,
            'token' => $resetToken,
            'new_password' => 'AnotherPassword123!',
            'confirm_password' => 'AnotherPassword123!',
        ])->assertUnprocessable();
        $this->postJson('/api/customer/login', [
            'email' => $user->email,
            'password' => 'NewPassword123!',
        ])->assertOk()->assertJsonPath('user.email', $user->email);
    }

    public function test_invalid_or_expired_reset_token_does_not_change_password(): void
    {
        $this->seed();
        $user = User::factory()->create([
            'email' => 'customer-invalid-reset@example.com',
            'role' => 'customer',
            'status' => 'active',
            'password' => 'OldPassword123!',
        ]);

        $this->postJson('/api/customer/reset-password', [
            'email' => $user->email,
            'token' => 'not-a-valid-reset-token',
            'new_password' => 'NewPassword123!',
            'confirm_password' => 'NewPassword123!',
        ])->assertUnprocessable();

        $this->assertTrue(Hash::check('OldPassword123!', $user->refresh()->password));
    }
}
