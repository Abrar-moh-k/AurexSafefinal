<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\Order;
use App\Models\Payment;
use App\Models\RefundRequest;
use App\Models\Role;
use App\Models\User;
use App\Models\Vendor;
use App\Models\VendorWallet;
use App\Models\WithdrawalRequest;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Str;
use Tests\TestCase;

/**
 * Finance hardening: idempotency, separation of duties and atomic settlement.
 */
class AdminFinanceHardeningApiTest extends TestCase
{
    use RefreshDatabase;

    private function makeAdmin(string $email): User
    {
        $admin = User::factory()->create([
            'email' => $email,
            'password' => bcrypt('password'),
            'role' => 'admin',
            'status' => 'active',
        ]);
        $admin->adminRoles()->attach(Role::query()->where('slug', 'super-admin')->firstOrFail());

        return $admin;
    }

    private function headers(User $admin, string $tokenName): array
    {
        return ['Authorization' => 'Bearer ' . $admin->createToken($tokenName)->plainTextToken];
    }

    /** Each request must resolve its own bearer token, as a real HTTP request does. */
    private function asBearer(array $headers): static
    {
        app('auth')->forgetGuards();

        return $this->withHeaders($headers);
    }

    public function test_refund_request_is_idempotent_and_requires_an_independent_reviewer(): void
    {
        $this->seed();
        $maker = $this->makeAdmin('finance.maker@aurexsafe.test');
        $checker = $this->makeAdmin('finance.checker@aurexsafe.test');
        $customer = User::query()->where('email', 'customer@aurexsafe.test')->firstOrFail();
        $order = Order::create([
            'customer_id' => $customer->id,
            'order_number' => 'ORD-REF-001',
            'status' => 'delivered',
            'payment_method' => 'cash_on_delivery',
            'payment_status' => 'paid',
            'subtotal' => 100,
            'shipping_fee' => 0,
            'tax' => 0,
            'discount' => 0,
            'total' => 100,
            'delivery_address' => ['city' => 'صنعاء'],
            'delivered_at' => now(),
        ]);
        $payment = Payment::create([
            'order_id' => $order->id,
            'customer_id' => $customer->id,
            'provider' => 'test',
            'idempotency_key' => Str::uuid()->toString(),
            'amount' => 100,
            'currency' => 'SAR',
            'status' => 'paid',
            'paid_at' => now(),
        ]);

        $makerHeaders = $this->headers($maker, 'refund-maker');
        $checkerHeaders = $this->headers($checker, 'refund-checker');
        $payload = ['amount' => 25, 'reason' => 'طلب عميل', 'idempotency_key' => 'refund-key-001'];
        $this->asBearer($makerHeaders)->postJson('/api/admin/payments/' . $payment->id . '/refund-requests',
            array_merge($payload, ['amount' => '25.001']))->assertStatus(422)->assertJsonValidationErrors(['amount']);
        $this->asBearer($makerHeaders)->postJson('/api/admin/payments/' . $payment->id . '/refund-requests',
            array_merge($payload, ['amount' => '2.5e1']))->assertStatus(422)->assertJsonValidationErrors(['amount']);
        $this->assertDatabaseCount('refund_requests', 0);

        $first = $this->asBearer($makerHeaders)
            ->postJson('/api/admin/payments/' . $payment->id . '/refund-requests', $payload)
            ->assertCreated()
            ->assertJsonPath('data.status', 'pending_approval');

        // Retried creation returns the original record instead of double-booking the refund.
        $this->asBearer($makerHeaders)
            ->postJson('/api/admin/payments/' . $payment->id . '/refund-requests', $payload)
            ->assertOk()
            ->assertJsonPath('data.id', $first->json('data.id'));

        $otherPayment = Payment::create([
            'order_id' => $order->id, 'customer_id' => $customer->id, 'provider' => 'test',
            'idempotency_key' => Str::uuid()->toString(), 'amount' => 100, 'currency' => 'SAR', 'status' => 'paid', 'paid_at' => now(),
        ]);
        $this->asBearer($makerHeaders)->postJson('/api/admin/payments/' . $payment->id . '/refund-requests',
            array_merge($payload, ['amount' => 30]))->assertStatus(409);
        $this->asBearer($makerHeaders)->postJson('/api/admin/payments/' . $payment->id . '/refund-requests',
            array_merge($payload, ['reason' => 'سبب مختلف']))->assertStatus(409);
        $this->asBearer($makerHeaders)->postJson('/api/admin/payments/' . $otherPayment->id . '/refund-requests', $payload)->assertStatus(409);
        $this->asBearer($checkerHeaders)->postJson('/api/admin/payments/' . $payment->id . '/refund-requests', $payload)->assertStatus(409);
        $this->assertDatabaseCount('refund_requests', 1);

        $refundId = $first->json('data.id');

        // Maker/checker: the creator may never approve their own request.
        $this->asBearer($makerHeaders)
            ->putJson('/api/admin/refund-requests/' . $refundId . '/review', [
                'status' => 'approved_pending_provider',
                'review_note' => 'محاولة اعتماد ذاتي',
            ])
            ->assertForbidden();

        $this->asBearer($checkerHeaders)
            ->putJson('/api/admin/refund-requests/' . $refundId . '/review', [
                'status' => 'approved_pending_provider',
                'review_note' => 'مراجعة مستقلة',
            ])
            ->assertOk()
            ->assertJsonPath('data.status', 'approved_pending_provider');

        // A decided request cannot be decided twice.
        $this->asBearer($checkerHeaders)
            ->putJson('/api/admin/refund-requests/' . $refundId . '/review', [
                'status' => 'rejected',
                'review_note' => 'محاولة ثانية',
            ])
            ->assertStatus(422);
    }

    public function test_refund_settlement_moves_money_once_and_requires_provider_reference(): void
    {
        $this->seed();
        $maker = $this->makeAdmin('refund.maker2@aurexsafe.test');
        $checker = $this->makeAdmin('refund.checker2@aurexsafe.test');
        $customer = User::query()->where('email', 'customer@aurexsafe.test')->firstOrFail();
        $order = Order::create([
            'customer_id' => $customer->id,
            'order_number' => 'ORD-REF-002',
            'status' => 'delivered',
            'payment_method' => 'cash_on_delivery',
            'payment_status' => 'paid',
            'subtotal' => 80,
            'shipping_fee' => 0,
            'tax' => 0,
            'discount' => 0,
            'total' => 80,
            'delivery_address' => ['city' => 'صنعاء'],
            'delivered_at' => now(),
        ]);
        $payment = Payment::create([
            'order_id' => $order->id,
            'customer_id' => $customer->id,
            'provider' => 'bank_transfer',
            'idempotency_key' => Str::uuid()->toString(),
            'amount' => 80,
            'currency' => 'SAR',
            'status' => 'paid',
            'paid_at' => now(),
        ]);

        $refund = RefundRequest::create([
            'payment_id' => $payment->id,
            'requested_by' => $maker->id,
            'idempotency_key' => 'refund-settle-1',
            'amount' => 80,
            'reason' => 'إلغاء الطلب بالكامل',
            'status' => 'approved_pending_provider',
            'reviewed_by' => $checker->id,
            'reviewed_at' => now(),
        ]);

        $makerHeaders = $this->headers($maker, 'refund-settle-maker');
        $checkerHeaders = $this->headers($checker, 'refund-settle-checker');

        $this->asBearer($checkerHeaders)
            ->postJson('/api/admin/refund-requests/' . $refund->id . '/settle', ['provider_reference' => ''])
            ->assertStatus(422);

        $this->asBearer($makerHeaders)
            ->postJson('/api/admin/refund-requests/' . $refund->id . '/settle', ['provider_reference' => 'BANK-REF-1'])
            ->assertForbidden();

        $this->asBearer($checkerHeaders)
            ->postJson('/api/admin/refund-requests/' . $refund->id . '/settle', ['provider_reference' => 'BANK-REF-1'])
            ->assertOk()
            ->assertJsonPath('data.status', 'completed');

        $this->assertDatabaseHas('refund_requests', ['id' => $refund->id, 'status' => 'completed', 'provider_reference' => 'BANK-REF-1']);
        $this->assertDatabaseHas('payments', ['id' => $payment->id, 'status' => 'refunded']);

        // Second settlement is refused — money can never move twice.
        $this->asBearer($checkerHeaders)
            ->postJson('/api/admin/refund-requests/' . $refund->id . '/settle', ['provider_reference' => 'BANK-REF-1'])
            ->assertStatus(422);
    }

    public function test_withdrawal_request_rejects_duplicate_and_does_not_move_balance_before_settlement(): void
    {
        $this->seed();
        $maker = $this->makeAdmin('withdraw.maker@aurexsafe.test');
        $checker = $this->makeAdmin('withdraw.checker@aurexsafe.test');
        $vendor = Vendor::query()->firstOrFail();
        $wallet = VendorWallet::create([
            'vendor_id' => $vendor->id,
            'balance' => 200,
            'pending_balance' => 0,
            'lifetime_earnings' => 200,
            'total_withdrawn' => 0,
            'currency' => 'SAR',
            'status' => 'active',
        ]);

        $makerHeaders = $this->headers($maker, 'withdraw-maker');
        $checkerHeaders = $this->headers($checker, 'withdraw-checker');
        $payload = ['amount' => 50, 'reason' => 'تسوية دورية', 'idempotency_key' => 'withdraw-key-001'];
        $url = '/api/admin/wallets/' . $wallet->id . '/withdrawal-requests';
        $this->asBearer($makerHeaders)->postJson($url, array_merge($payload, ['amount' => '50.001']))
            ->assertStatus(422)->assertJsonValidationErrors(['amount']);
        $this->asBearer($makerHeaders)->postJson($url, array_merge($payload, ['amount' => '5e1']))
            ->assertStatus(422)->assertJsonValidationErrors(['amount']);
        $this->assertDatabaseCount('withdrawal_requests', 0);

        $created = $this->asBearer($makerHeaders)
            ->postJson('/api/admin/wallets/' . $wallet->id . '/withdrawal-requests', $payload)
            ->assertCreated()
            ->assertJsonPath('data.status', 'pending_approval');

        $this->asBearer($makerHeaders)
            ->postJson('/api/admin/wallets/' . $wallet->id . '/withdrawal-requests', $payload)
            ->assertOk()->assertJsonPath('data.id', $created->json('data.id'));
        $this->asBearer($makerHeaders)->postJson($url, array_merge($payload, ['amount' => 51]))->assertStatus(409);
        $this->asBearer($makerHeaders)->postJson($url, array_merge($payload, ['reason' => 'سبب مختلف']))->assertStatus(409);
        $this->asBearer($checkerHeaders)->postJson($url, $payload)->assertStatus(409);
        $otherUser = User::factory()->create(['role' => 'vendor', 'status' => 'active']);
        $otherVendor = Vendor::create(['user_id' => $otherUser->id, 'store_name' => 'Other synthetic vendor', 'status' => 'active']);
        $otherWallet = VendorWallet::create(['vendor_id' => $otherVendor->id, 'balance' => 200, 'pending_balance' => 0,
            'lifetime_earnings' => 200, 'total_withdrawn' => 0, 'currency' => 'SAR', 'status' => 'active']);
        $this->asBearer($makerHeaders)->postJson('/api/admin/wallets/' . $otherWallet->id . '/withdrawal-requests', $payload)->assertStatus(409);
        $this->assertDatabaseCount('withdrawal_requests', 1);

        $this->asBearer($makerHeaders)
            ->putJson('/api/admin/withdrawal-requests/' . $created->json('data.id') . '/review', [
                'status' => 'approved_pending_provider',
                'review_note' => 'اعتماد ذاتي غير مسموح',
            ])
            ->assertForbidden();

        $this->asBearer($checkerHeaders)
            ->putJson('/api/admin/withdrawal-requests/' . $created->json('data.id') . '/review', [
                'status' => 'approved_pending_provider',
                'review_note' => 'بانتظار مزود التحويل',
            ])
            ->assertOk();

        // Approval alone does not touch the balance: settlement does.
        $this->assertDatabaseHas('vendor_wallets', ['id' => $wallet->id, 'balance' => 200]);

        $this->asBearer($checkerHeaders)
            ->postJson('/api/admin/withdrawal-requests/' . $created->json('data.id') . '/settle', ['provider_reference' => 'WIRE-778'])
            ->assertOk()
            ->assertJsonPath('data.status', 'completed');

        $this->assertDatabaseHas('vendor_wallets', ['id' => $wallet->id, 'balance' => 150, 'total_withdrawn' => 50]);
        $this->assertDatabaseHas('wallet_transactions', ['wallet_id' => $wallet->id, 'type' => 'withdrawal', 'balance_after' => 150]);

        $this->asBearer($checkerHeaders)
            ->postJson('/api/admin/withdrawal-requests/' . $created->json('data.id') . '/settle', ['provider_reference' => 'WIRE-778'])
            ->assertStatus(422);

        $this->assertDatabaseHas('vendor_wallets', ['id' => $wallet->id, 'balance' => 150]);
    }

    public function test_withdrawal_request_cannot_exceed_available_balance(): void
    {
        $this->seed();
        $maker = $this->makeAdmin('withdraw.over@aurexsafe.test');
        $vendor = Vendor::query()->firstOrFail();
        $wallet = VendorWallet::create([
            'vendor_id' => $vendor->id,
            'balance' => 40,
            'pending_balance' => 0,
            'lifetime_earnings' => 40,
            'total_withdrawn' => 0,
            'currency' => 'SAR',
            'status' => 'active',
        ]);

        $this->withHeaders($this->headers($maker, 'withdraw-over'))
            ->postJson('/api/admin/wallets/' . $wallet->id . '/withdrawal-requests', [
                'amount' => 100,
                'reason' => 'أكثر من الرصيد',
                'idempotency_key' => 'withdraw-over-1',
            ])
            ->assertStatus(422);

        $this->assertDatabaseMissing('withdrawal_requests', ['wallet_id' => $wallet->id]);
    }
}
