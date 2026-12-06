<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\User;
use App\Notifications\VendorPasswordResetCodeNotification;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Notification;
use Illuminate\Support\Facades\Config;
use Tests\TestCase;

class VendorAuthApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_vendor_registration_creates_pending_user_and_vendor_transactionally(): void
    {
        $this->seed();
        $response = $this->postJson('/api/vendor/register', [
            'owner_name' => 'أحمد محمد',
            'email' => 'new-vendor@example.com',
            'phone' => '+967777000111',
            'store_name' => 'Safe Tech Store',
            'store_description' => 'متجر متخصص في منتجات الأمن والسلامة التقنية.',
            'business_type' => 'security_devices',
            'city' => 'صنعاء',
            'address' => 'شارع الزبيري',
            'password' => 'StrongPassword123!',
            'password_confirmation' => 'StrongPassword123!',
            'terms_accepted' => true,
        ]);

        $response->assertCreated()->assertJsonPath('data.vendor.status', 'pending')->assertJsonPath('requires_approval', true);
        $user = User::query()->where('email', 'new-vendor@example.com')->firstOrFail();
        $this->assertSame('vendor', $user->role);
        $this->assertSame('pending', $user->status);
        $this->assertDatabaseHas('vendors', ['user_id' => $user->id, 'store_name' => 'Safe Tech Store', 'status' => 'pending']);
        $this->assertTrue(Hash::check('StrongPassword123!', $user->password));
    }

    public function test_pending_vendor_cannot_login_and_active_vendor_can_login_and_read_me(): void
    {
        $this->seed();
        $user = User::factory()->create(['email' => 'vendor-auth@example.com', 'role' => 'vendor', 'status' => 'pending', 'password' => 'StrongPassword123!']);
        $user->vendor()->create(['store_name' => 'Pending Store', 'status' => 'pending']);
        $this->postJson('/api/vendor/login', ['email' => $user->email, 'password' => 'StrongPassword123!'])->assertForbidden()->assertJsonPath('account_status', 'pending');
        $user->forceFill(['status' => 'active'])->save();
        $user->vendor->forceFill(['status' => 'active'])->save();
        $login = $this->postJson('/api/vendor/login', ['email' => $user->email, 'password' => 'StrongPassword123!'])->assertOk()->assertJsonStructure(['token', 'vendor']);
        $this->withHeader('Authorization', 'Bearer ' . $login->json('token'))->getJson('/api/vendor/me')->assertOk()->assertJsonPath('vendor.store_name', 'Pending Store');
    }

    public function test_vendor_password_reset_uses_one_time_otp_and_invalidates_tokens(): void
    {
        $this->seed();
        Notification::fake();
        $user = User::factory()->create(['email' => 'vendor-reset@example.com', 'role' => 'vendor', 'status' => 'active']);
        $user->vendor()->create(['store_name' => 'Reset Store', 'status' => 'active']);
        $forgot = $this->postJson('/api/vendor/forgot-password', ['email' => $user->email])->assertOk();
        $code = null;
        Notification::assertSentOnDemand(VendorPasswordResetCodeNotification::class, function (VendorPasswordResetCodeNotification $notification) use (&$code): bool {
            $code = $notification->code;
            return true;
        });
        $this->assertIsString($code);
        $this->postJson('/api/vendor/verify-reset-code', ['email' => $user->email, 'code' => $code])->assertOk();
        $this->postJson('/api/vendor/reset-password', ['email' => $user->email, 'code' => $code, 'new_password' => 'NewStrongPassword123!', 'new_password_confirmation' => 'NewStrongPassword123!'])->assertOk();
        $this->assertTrue(Hash::check('NewStrongPassword123!', $user->refresh()->password));
        $this->postJson('/api/vendor/reset-password', ['email' => $user->email, 'code' => $code, 'new_password' => 'AnotherPassword123!', 'new_password_confirmation' => 'AnotherPassword123!'])->assertUnprocessable();
    }

    public function test_vendor_register_requires_strong_password_and_terms(): void
    {
        $this->postJson('/api/vendor/register', ['owner_name' => 'Test', 'email' => 'invalid-vendor@example.com', 'phone' => '777000111', 'store_name' => 'Store', 'store_description' => 'وصف متجر مناسب', 'business_type' => 'security', 'city' => 'صنعاء', 'address' => 'عنوان', 'password' => 'password', 'password_confirmation' => 'password', 'terms_accepted' => false])->assertUnprocessable()->assertJsonValidationErrors(['password', 'terms_accepted']);
    }

    public function test_vendor_contact_otp_fails_explicitly_when_sms_provider_is_not_configured(): void
    {
        $this->seed();
        Config::set('services.sms.driver', '');
        $user = User::factory()->create(['role' => 'vendor', 'status' => 'pending']);
        $vendor = $user->vendor()->create(['store_name' => 'OTP Store', 'status' => 'pending']);
        $token = $user->createToken('test', ['vendor:onboarding'])->plainTextToken;

        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/vendor/onboarding/contact/send-otp', ['channel' => 'phone'])
            ->assertStatus(503)
            ->assertJsonPath('code', 'delivery_failed');

        $this->assertDatabaseMissing('vendor_contact_verifications', ['vendor_id' => $vendor->id, 'channel' => 'phone']);
    }
}
