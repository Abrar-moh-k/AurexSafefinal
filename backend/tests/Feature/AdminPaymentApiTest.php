<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\Order;
use App\Models\Payment;
use App\Models\Role;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Str;
use Tests\TestCase;

class AdminPaymentApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_admin_can_list_and_view_payments_with_operational_stats(): void
    {
        $this->seed();
        $admin = User::query()->where('email', 'admin@aurexsafe.test')->firstOrFail();
        $customer = User::query()->where('email', 'customer@aurexsafe.test')->firstOrFail();
        $order = Order::create(['customer_id' => $customer->id, 'order_number' => 'ORD-PAY-001', 'status' => 'delivered', 'payment_method' => 'cash_on_delivery', 'payment_status' => 'paid', 'subtotal' => 100, 'shipping_fee' => 0, 'tax' => 0, 'discount' => 0, 'total' => 100, 'delivery_address' => ['city' => 'صنعاء'], 'delivered_at' => now()]);
        $payment = Payment::create(['order_id' => $order->id, 'customer_id' => $customer->id, 'provider' => 'cash_on_delivery', 'idempotency_key' => Str::uuid()->toString(), 'amount' => 100, 'currency' => 'SAR', 'status' => 'paid', 'paid_at' => now()]);
        Payment::create(['order_id' => $order->id, 'customer_id' => $customer->id, 'provider' => 'cash_on_delivery', 'idempotency_key' => Str::uuid()->toString(), 'amount' => 50, 'currency' => 'SAR', 'status' => 'failed', 'failure_code' => 'test_failure']);
        $token = $admin->createToken('admin-payment-test')->plainTextToken;
        $headers = ['Authorization' => 'Bearer ' . $token];

        $this->withHeaders($headers)->getJson('/api/admin/payments?search=ORD-PAY-001')->assertOk()->assertJsonPath('data.0.id', $payment->id)->assertJsonPath('data.0.status', 'paid')->assertJsonPath('stats.paid_amount', 100)->assertJsonPath('stats.failed_amount', 50);
        $this->withHeaders($headers)->getJson('/api/admin/payments/' . $payment->id)->assertOk()->assertJsonPath('data.order_number', 'ORD-PAY-001')->assertJsonPath('data.customer.name', $customer->name);
    }

    public function test_moderator_cannot_view_payments_without_finance_permission(): void
    {
        $this->seed();
        $moderator = User::factory()->create(['role' => 'admin', 'status' => 'active']);
        $moderator->adminRoles()->attach(Role::query()->where('slug', 'moderator')->firstOrFail());
        $token = $moderator->createToken('moderator-payment-test')->plainTextToken;
        $this->withHeader('Authorization', 'Bearer ' . $token)->getJson('/api/admin/payments')->assertForbidden();
    }
}
