<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\ChatbotConversation;
use App\Models\ChatbotMessage;
use App\Models\DeliveryDriver;
use App\Models\DeliveryDocument;
use App\Models\VendorWallet;
use App\Models\Order;
use App\Models\Payment;
use App\Models\User;
use App\Models\Vendor;
use App\Models\WithdrawalRequest;
use Database\Seeders\DatabaseSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class ProductionAuditRegressionTest extends TestCase
{
    use RefreshDatabase;

    public function test_public_home_recognizes_authenticated_customer_bearer_token(): void
    {
        $this->seed(DatabaseSeeder::class);
        $customer = User::query()->where('email', 'customer@aurexsafe.test')->firstOrFail();
        $token = $customer->createToken('customer-mobile')->plainTextToken;

        $guestResponse = $this->getJson('/api/customer/home');
        $guestResponse->assertOk()->assertJsonPath('data.user.role', 'guest');

        // The framework's in-process test guard is cached across requests.
        app('auth')->forgetGuards();
        $authResponse = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->getJson('/api/customer/home');
        $authResponse->assertOk()
            ->assertJsonPath('data.user.role', 'customer')
            ->assertJsonPath('data.user.id', $customer->id);
    }

    public function test_suspended_user_with_existing_token_is_blocked_immediately(): void
    {
        $this->seed(DatabaseSeeder::class);
        $customer = User::query()->where('email', 'customer@aurexsafe.test')->firstOrFail();
        $admin = User::query()->where('email', 'admin@aurexsafe.test')->firstOrFail();
        $token = $customer->createToken('customer-mobile')->plainTextToken;

        Sanctum::actingAs($admin);
        $this->putJson("/api/admin/users/{$customer->id}/status", [
            'status' => 'suspended',
            'reason' => 'مراجعة أمنية',
        ])->assertOk();

        $this->assertDatabaseCount('personal_access_tokens', 0);

        $customer->update(['status' => 'suspended']);
        Sanctum::actingAs($customer);
        $this->getJson('/api/customer/account')->assertForbidden();
    }

    public function test_vendor_without_profile_cannot_read_other_tenants_chatbot_history(): void
    {
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $conversation = ChatbotConversation::create([
            'customer_id' => $customer->id,
            'vendor_id' => null,
            'title' => 'Private customer chat',
            'last_message_at' => now(),
        ]);
        ChatbotMessage::create([
            'conversation_id' => $conversation->id,
            'sender' => 'user',
            'body' => 'Sensitive customer question',
        ]);

        $orphanVendorUser = User::factory()->create(['role' => 'vendor', 'status' => 'active']);
        Sanctum::actingAs($orphanVendorUser);

        $this->getJson('/api/vendor/chatbot/history')
            ->assertStatus(422)
            ->assertJsonPath('success', false);
    }

    public function test_vendor_report_uses_platform_amount_without_sql_error(): void
    {
        $this->seed(DatabaseSeeder::class);
        $vendorUser = User::query()->where('email', 'vendor@aurexsafe.test')->firstOrFail();
        Sanctum::actingAs($vendorUser);

        $this->getJson('/api/vendor/account/report')
            ->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonStructure([
                'data' => [
                    'sales_total',
                    'commission_total',
                    'net_earnings',
                    'available_balance',
                ],
            ]);
    }

    public function test_admin_can_review_vendor_requested_withdrawal(): void
    {
        $this->seed(DatabaseSeeder::class);
        $vendor = Vendor::query()->firstOrFail();
        $admin = User::query()->where('email', 'admin@aurexsafe.test')->firstOrFail();

        $wallet = VendorWallet::firstOrCreate(['vendor_id' => $vendor->id], ['balance' => 150, 'status' => 'active']);
        $withdrawal = WithdrawalRequest::query()->create([
            'wallet_id' => $wallet->id,
            'vendor_id' => $vendor->id,
            'requested_by' => $vendor->user_id,
            'idempotency_key' => 'regression-vendor-withdrawal-1',
            'reason' => 'طلب اختبار',
            'amount' => 150,
            'currency' => 'SAR',
            'payout_method' => 'bank_transfer',
            'iban' => 'SA4420000001234567891234',
            'bank_name' => 'Al Rajhi',
            'account_holder_name' => 'Aurex Vendor',
            'status' => 'requested',
        ]);

        Sanctum::actingAs($admin);
        $this->putJson("/api/admin/withdrawal-requests/{$withdrawal->id}/review", [
            'status' => 'approved_pending_provider',
            'review_note' => 'تم التحقق من الرصيد والحساب البنكي.',
        ])->assertOk()->assertJsonPath('data.status', 'approved_pending_provider');
    }

    public function test_admin_can_approve_delivery_driver_and_driver_can_toggle_availability(): void
    {
        $this->seed(DatabaseSeeder::class);
        $this->postJson('/api/delivery/register', [
            'name' => 'أحمد المندوب',
            'email' => 'Driver.New@AurexSafe.com',
            'phone' => '778800901',
            'password' => 'Password@123',
            'password_confirmation' => 'Password@123',
            'city' => 'صنعاء',
            'vehicle_type' => 'motorcycle',
            'accept_terms' => true,
            'accept_privacy' => true,
            'accept_field_policy' => true,
        ])->assertCreated();

        $driver = DeliveryDriver::query()->latest('id')->firstOrFail();
        $this->assertSame('pending', $driver->status);

        $admin = User::query()->where('email', 'admin@aurexsafe.test')->firstOrFail();
        Sanctum::actingAs($admin);
        $this->putJson("/api/admin/delivery-drivers/{$driver->id}/status", [
            'status' => 'active',
        ])->assertOk()->assertJsonPath('data.status', 'active');

        DeliveryDocument::create([
            'delivery_driver_id' => $driver->id,
            'document_type' => 'driver_license',
            'review_status' => 'approved',
            'expires_at' => now()->addYear(),
        ]);
        Sanctum::actingAs($driver->fresh()->user);
        $this->putJson('/api/delivery/availability', ['is_available' => true])
            ->assertOk()
            ->assertJsonPath('data.is_available', true);
    }

    public function test_payment_webhook_verifies_hmac_signature_and_updates_order(): void
    {
        $this->seed(DatabaseSeeder::class);
        config([
            'services.payment_gateway.enabled' => true,
            'services.payment_gateway.provider' => 'moyasar',
            'services.payment_gateway.base_url' => 'https://api.moyasar.com/v1',
            'services.payment_gateway.secret_key' => 'sk_test_configured_in_memory',
            'services.payment_gateway.webhook_secret' => 'whsec_unit_test_secret',
        ]);

        $customer = User::query()->where('email', 'customer@aurexsafe.test')->firstOrFail();
        $order = Order::query()->create([
            'customer_id' => $customer->id,
            'order_number' => 'AX-WEBHOOK-1001',
            'status' => 'pending',
            'subtotal' => 200,
            'delivery_fee' => 0,
            'discount_total' => 0,
            'total' => 200,
            'currency' => 'SAR',
            'payment_method' => 'moyasar',
            'payment_status' => 'pending',
            'delivery_address' => ['city' => 'صنعاء', 'address_line' => 'حدة'],
        ]);

        $payment = Payment::query()->create([
            'order_id' => $order->id,
            'customer_id' => $customer->id,
            'provider' => 'moyasar',
            'provider_payment_id' => 'pay_test_9001',
            'idempotency_key' => 'idem-webhook-9001',
            'amount' => 200.00,
            'currency' => 'SAR',
            'status' => 'initiated',
        ]);

        $payload = json_encode([
            'provider_payment_id' => 'pay_test_9001',
            'status' => 'paid',
            'amount' => 200.00,
            'currency' => 'SAR',
        ], JSON_THROW_ON_ERROR);

        $badSig = 'invalid-signature';
        $this->call('POST', '/api/webhooks/payments/moyasar', [], [], [], [
            'CONTENT_TYPE' => 'application/json',
            'HTTP_ACCEPT' => 'application/json',
            'HTTP_X_WEBHOOK_SIGNATURE' => $badSig,
        ], $payload)->assertUnauthorized();

        $validSig = hash_hmac('sha256', $payload, 'whsec_unit_test_secret');
        $this->call('POST', '/api/webhooks/payments/moyasar', [], [], [], [
            'CONTENT_TYPE' => 'application/json',
            'HTTP_ACCEPT' => 'application/json',
            'HTTP_X_WEBHOOK_SIGNATURE' => $validSig,
        ], $payload)->assertOk()->assertJsonPath('success', true);

        $this->assertSame('paid', $payment->fresh()->status);
        $this->assertSame('paid', $order->fresh()->payment_status);
    }
}
