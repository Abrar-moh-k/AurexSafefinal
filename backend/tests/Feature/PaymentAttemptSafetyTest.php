<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\Order;
use App\Models\Payment;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Str;
use Tests\TestCase;

class PaymentAttemptSafetyTest extends TestCase
{
    use RefreshDatabase;

    private function order(User $customer, string $status = 'pending', string $paymentStatus = 'pending'): Order
    {
        return Order::create([
            'customer_id' => $customer->id, 'order_number' => 'PAY-SAFE-' . bin2hex(random_bytes(8)),
            'status' => $status, 'payment_method' => 'bank_transfer', 'payment_status' => $paymentStatus,
            'subtotal' => 100, 'shipping_fee' => 0, 'tax' => 0, 'discount' => 0, 'total' => 100,
            'delivery_address' => ['city' => 'Synthetic'],
        ]);
    }

    private function payment(Order $order, string $provider, string $status, ?string $externalId = null): Payment
    {
        return Payment::create([
            'order_id' => $order->id, 'customer_id' => $order->customer_id, 'provider' => $provider,
            'provider_payment_id' => $externalId, 'idempotency_key' => (string) Str::uuid(),
            'amount' => 100, 'currency' => 'SAR', 'status' => $status,
        ]);
    }

    private function gatewayConfig(): void
    {
        config([
            'services.payment_gateway.enabled' => true,
            'services.payment_gateway.provider' => 'synthetic',
            'services.payment_gateway.base_url' => 'https://gateway.example.test/v1',
            'services.payment_gateway.secret_key' => 'synthetic-key-in-memory',
            'services.payment_gateway.webhook_secret' => 'synthetic-webhook-secret',
        ]);
    }

    private function webhook(string $id, string $status, string $amount = '100.00', string $currency = 'SAR', bool $validSignature = true)
    {
        $body = json_encode(['provider_payment_id' => $id, 'status' => $status, 'amount' => $amount, 'currency' => $currency], JSON_THROW_ON_ERROR);
        $signature = $validSignature ? hash_hmac('sha256', $body, 'synthetic-webhook-secret') : 'invalid';
        return $this->call('POST', '/api/webhooks/payments/synthetic', [], [], [], [
            'CONTENT_TYPE' => 'application/json', 'HTTP_ACCEPT' => 'application/json', 'HTTP_X_WEBHOOK_SIGNATURE' => $signature,
        ], $body);
    }

    public function test_customer_replays_identical_attempt_and_conflicting_or_second_attempts_fail_closed(): void
    {
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $order = $this->order($customer);
        $otherOrder = $this->order($customer);
        $url = "/api/customer/orders/{$order->id}/payments/intent";
        $payload = ['provider' => 'bank_transfer', 'idempotency_key' => 'bank-attempt-001', 'payment_proof_url' => 'http://localhost/storage/proof-a.png'];
        $api = $this->actingAs($customer, 'sanctum');
        $id = $api->postJson($url, $payload)->assertOk()->assertJsonPath('data.status', 'pending')->json('data.id');
        $api->postJson($url, $payload)->assertOk()->assertJsonPath('data.id', $id);
        $api->postJson($url, array_merge($payload, ['provider' => 'cash_on_delivery']))->assertStatus(409);
        $api->postJson($url, array_merge($payload, ['payment_proof_url' => 'http://localhost/storage/proof-b.png']))->assertStatus(409);
        $api->postJson("/api/customer/orders/{$otherOrder->id}/payments/intent", $payload)->assertStatus(409);
        $api->postJson($url, array_merge($payload, ['idempotency_key' => 'different-key']))->assertStatus(409);
        $this->assertDatabaseCount('payments', 1);
        $order->update(['status' => 'cancelled']);
        $api->postJson($url, $payload)->assertOk()->assertJsonPath('data.id', $id);
        $api->postJson($url, array_merge($payload, ['idempotency_key' => 'another-key']))->assertUnprocessable();
    }

    public function test_receipt_identifies_the_attempt_and_session_switch_guard_cannot_authorize_another_user(): void
    {
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $other = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $order = $this->order($customer);
        $url = "/api/customer/orders/{$order->id}/payments/intent";
        $payload = ['provider' => 'bank_transfer', 'idempotency_key' => 'customer-durable-test',
            'payment_proof_url' => 'http://localhost/storage/proof.png', 'expected_user_id' => $other->id];
        $api = $this->actingAs($customer, 'sanctum');
        $api->postJson($url, $payload)->assertStatus(409);
        $this->assertDatabaseCount('payments', 0);

        $payload['expected_user_id'] = $customer->id;
        $api->postJson($url, $payload)->assertOk()
            ->assertJsonPath('data.customer_id', $customer->id)
            ->assertJsonPath('data.order_id', $order->id)
            ->assertJsonPath('data.idempotency_key', 'customer-durable-test')
            ->assertJsonPath('data.requested_provider', 'bank_transfer')
            ->assertJsonPath('data.requires_reconciliation', false)
            ->assertJsonPath('data.payment_proof_url', $payload['payment_proof_url']);
        $api->getJson("/api/customer/orders/{$order->id}/payment?expected_user_id={$other->id}")->assertStatus(409);
        $api->getJson("/api/customer/orders/{$order->id}/payment?expected_user_id={$customer->id}")->assertOk()
            ->assertJsonPath('data.idempotency_key', 'customer-durable-test');
        $this->actingAs($other, 'sanctum')
            ->getJson("/api/customer/orders/{$order->id}/payment?expected_user_id={$other->id}")->assertNotFound();
        $this->actingAs($other, 'sanctum')->postJson($url, $payload)->assertStatus(409);
        $payload['expected_user_id'] = $other->id;
        $this->actingAs($other, 'sanctum')->postJson($url, $payload)->assertNotFound();
        $this->assertDatabaseCount('payments', 1);
    }

    public function test_legacy_failed_gateway_without_provider_reference_stays_reserved_for_reconciliation(): void
    {
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $order = $this->order($customer, 'pending', 'failed');
        $payment = $this->payment($order, 'synthetic', 'failed');
        $api = $this->actingAs($customer, 'sanctum');
        $api->getJson("/api/customer/orders/{$order->id}/payment")->assertOk()
            ->assertJsonPath('data.requested_provider', 'online_gateway')
            ->assertJsonPath('data.requires_reconciliation', true);
        $api->postJson("/api/customer/orders/{$order->id}/payments/intent", [
            'provider' => 'bank_transfer', 'idempotency_key' => 'new-unsafe-attempt',
        ])->assertStatus(409);
        $api->postJson("/api/customer/orders/{$order->id}/payments/intent", [
            'provider' => 'online_gateway', 'idempotency_key' => $payment->idempotency_key,
        ])->assertStatus(202)->assertJsonPath('data.requires_reconciliation', true);
        $this->assertDatabaseCount('payments', 1);
    }

    public function test_admin_review_is_single_decision_and_rejecting_an_old_proof_does_not_erase_a_paid_order(): void
    {
        $this->seed();
        $admin = User::query()->where('email', 'admin@aurexsafe.test')->firstOrFail();
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $order = $this->order($customer, 'pending', 'paid');
        $this->payment($order, 'synthetic', 'paid', 'already-paid');
        $pending = $this->payment($order, 'bank_transfer', 'pending');
        $api = $this->actingAs($admin, 'sanctum');
        $api->postJson("/api/admin/payments/{$pending->id}/verify", [])->assertStatus(409);
        $api->postJson("/api/admin/payments/{$pending->id}/reject", ['verification_note' => 'stale proof'])->assertOk();
        $api->postJson("/api/admin/payments/{$pending->id}/reject", ['verification_note' => 'again'])->assertStatus(409);
        $this->assertSame('paid', $order->fresh()->payment_status);
        $this->assertSame('failed', $pending->fresh()->status);
        $this->assertSame(1, DB::table('customer_notifications')->where('order_id', $order->id)->where('type', 'payment')->count());
        $this->assertSame(1, DB::table('activity_logs')->where('action', 'payment_rejected')->where('subject_id', $pending->id)->count());

        $cancelled = $this->order($customer, 'cancelled');
        $other = $this->payment($cancelled, 'bank_transfer', 'pending');
        $api->postJson("/api/admin/payments/{$other->id}/verify", [])->assertStatus(409);
        $this->assertSame('pending', $other->fresh()->status);
    }

    public function test_admin_may_reject_then_customer_start_a_fresh_bank_attempt(): void
    {
        $this->seed();
        $admin = User::query()->where('email', 'admin@aurexsafe.test')->firstOrFail();
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $order = $this->order($customer);
        $pending = $this->payment($order, 'bank_transfer', 'pending');
        $this->actingAs($admin, 'sanctum')->postJson("/api/admin/payments/{$pending->id}/reject", ['verification_note' => 'invalid proof'])->assertOk();
        $this->assertSame('failed', $order->fresh()->payment_status);
        $this->actingAs($customer, 'sanctum')->postJson("/api/customer/orders/{$order->id}/payments/intent", [
            'provider' => 'bank_transfer', 'idempotency_key' => 'new-after-reject',
        ])->assertOk()->assertJsonPath('data.status', 'pending');
        $this->assertSame('pending', $order->fresh()->payment_status);
    }

    public function test_webhook_checks_signature_amount_idempotency_and_holds_reversals(): void
    {
        $this->gatewayConfig();
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $order = $this->order($customer);
        $payment = $this->payment($order, 'synthetic', 'initiated', 'ext-one');
        $this->webhook('ext-one', 'paid', validSignature: false)->assertUnauthorized();
        $this->webhook('ext-one', 'paid', '100.001')->assertUnprocessable();
        $this->webhook('ext-one', 'paid', '99.99')->assertUnprocessable();
        $this->webhook('ext-one', 'paid', '100.00', 'USD')->assertUnprocessable();
        $this->webhook('ext-one', 'paid')->assertOk();
        $this->webhook('ext-one', 'paid')->assertOk()->assertJsonPath('message', 'Webhook already processed.');
        $this->webhook('ext-one', 'failed')->assertStatus(409);
        $this->webhook('ext-one', 'refunded')->assertStatus(409);
        $this->assertSame('paid', $payment->fresh()->status);
        $this->assertSame('paid', $order->fresh()->payment_status);
        $this->assertSame(1, DB::table('customer_notifications')->where('order_id', $order->id)->where('type', 'payment')->count());
    }

    public function test_webhook_holds_ambiguous_references_and_out_of_order_or_cancelled_success(): void
    {
        $this->gatewayConfig();
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $order = $this->order($customer);
        $failed = $this->payment($order, 'synthetic', 'failed', 'ext-failed');
        $this->webhook('ext-failed', 'paid')->assertStatus(409);
        $this->assertSame('failed', $failed->fresh()->status);

        $cancelled = $this->order($customer, 'cancelled');
        $pending = $this->payment($cancelled, 'synthetic', 'initiated', 'ext-cancelled');
        $this->webhook('ext-cancelled', 'paid')->assertStatus(409);
        $this->assertSame('initiated', $pending->fresh()->status);

        $paidOrder = $this->order($customer, 'pending', 'paid');
        $this->payment($paidOrder, 'bank_transfer', 'paid');
        $second = $this->payment($paidOrder, 'synthetic', 'initiated', 'ext-other-paid');
        $this->webhook('ext-other-paid', 'paid')->assertStatus(409);
        $this->webhook('ext-other-paid', 'failed')->assertOk();
        $this->assertSame('failed', $second->fresh()->status);
        $this->assertSame('paid', $paidOrder->fresh()->payment_status);

        $duplicateOrder = $this->order($customer);
        $this->payment($order, 'synthetic', 'initiated', 'ext-duplicate');
        $this->payment($duplicateOrder, 'synthetic', 'initiated', 'ext-duplicate');
        $this->webhook('ext-duplicate', 'paid')->assertStatus(409);
    }

    public function test_gateway_reservation_is_durable_and_same_key_does_not_send_again_after_unknown_result(): void
    {
        $this->gatewayConfig();
        $calls = 0;
        Http::fake(function () use (&$calls) {
            $calls++;
            throw new ConnectionException('synthetic timeout');
        });
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $order = $this->order($customer);
        $url = "/api/customer/orders/{$order->id}/payments/intent";
        $payload = ['provider' => 'online_gateway', 'idempotency_key' => 'uncertain-gateway-attempt'];
        $api = $this->actingAs($customer, 'sanctum');
        $api->postJson($url, $payload)->assertStatus(502);
        $this->assertSame(1, $calls);
        $payment = Payment::where('idempotency_key', $payload['idempotency_key'])->firstOrFail();
        $this->assertSame('initiated', $payment->status);
        $this->assertNull($payment->provider_payment_id);
        $api->postJson($url, $payload)->assertStatus(202)->assertJsonPath('data.id', $payment->id)
            ->assertJsonPath('data.requested_provider', 'online_gateway')
            ->assertJsonPath('data.requires_reconciliation', true);
        $api->postJson($url, array_merge($payload, ['idempotency_key' => 'different-gateway-key']))->assertStatus(409);
        $this->assertSame(1, $calls);
        $this->assertDatabaseCount('payments', 1);
    }

    public function test_successful_synthetic_gateway_replay_does_not_send_again(): void
    {
        $this->gatewayConfig();
        Http::fake(['https://gateway.example.test/v1/payments' => Http::response([
            'id' => 'synthetic-provider-id', 'status' => 'initiated', 'checkout_url' => 'https://checkout.example.test/session',
        ], 201)]);
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $order = $this->order($customer);
        $url = "/api/customer/orders/{$order->id}/payments/intent";
        $payload = ['provider' => 'online_gateway', 'idempotency_key' => 'successful-gateway-attempt'];
        $api = $this->actingAs($customer, 'sanctum');
        $id = $api->postJson($url, $payload)->assertOk()->assertJsonPath('data.checkout_url', 'https://checkout.example.test/session')
            ->assertJsonPath('data.requires_reconciliation', false)->json('data.id');
        $api->postJson($url, $payload)->assertOk()->assertJsonPath('data.id', $id);
        Http::assertSentCount(1);
        $this->assertDatabaseCount('payments', 1);
    }
}
