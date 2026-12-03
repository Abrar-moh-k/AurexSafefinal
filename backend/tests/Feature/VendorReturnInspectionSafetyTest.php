<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\Category;
use App\Models\InventoryLocation;
use App\Models\InventoryStock;
use App\Models\Order;
use App\Models\Payment;
use App\Models\Product;
use App\Models\ProductReturn;
use App\Models\RefundRequest;
use App\Models\User;
use App\Models\Vendor;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class VendorReturnInspectionSafetyTest extends TestCase
{
    use RefreshDatabase;

    private function fixture(float $approved = 0): array
    {
        $user = User::factory()->create(['role' => 'vendor', 'status' => 'active']);
        $vendor = Vendor::create(['user_id' => $user->id, 'store_name' => 'Synthetic vendor', 'status' => 'active']);
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $category = Category::create(['name' => 'Synthetic', 'status' => 'active']);
        $product = Product::create(['vendor_id' => $vendor->id, 'category_id' => $category->id, 'name' => 'Synthetic product', 'price' => 50, 'stock_quantity' => 8, 'status' => 'approved']);
        $main = InventoryLocation::create(['vendor_id' => $vendor->id, 'name' => 'Main', 'code' => 'MAIN', 'type' => 'warehouse', 'city' => 'Test', 'is_default' => true, 'is_active' => true]);
        $receiving = InventoryLocation::create(['vendor_id' => $vendor->id, 'name' => 'Receiving', 'code' => 'RCV', 'type' => 'warehouse', 'city' => 'Test', 'is_default' => false, 'is_active' => true]);
        $inactive = InventoryLocation::create(['vendor_id' => $vendor->id, 'name' => 'Inactive', 'code' => 'OFF', 'type' => 'warehouse', 'city' => 'Test', 'is_default' => false, 'is_active' => false]);
        InventoryStock::create(['location_id' => $main->id, 'product_id' => $product->id, 'available_quantity' => 5]);
        InventoryStock::create(['location_id' => $receiving->id, 'product_id' => $product->id, 'available_quantity' => 3]);
        $order = Order::create(['customer_id' => $customer->id, 'order_number' => 'RET-ORDER', 'status' => 'delivered', 'payment_method' => 'card', 'payment_status' => 'paid', 'subtotal' => 100, 'shipping_fee' => 0, 'tax' => 0, 'discount' => 0, 'total' => 100, 'delivery_address' => ['city' => 'Test']]);
        $orderItem = $order->items()->create(['product_id' => $product->id, 'vendor_id' => $vendor->id, 'product_name' => 'Synthetic', 'quantity' => 2, 'unit_price' => 50, 'line_total' => 100]);
        $return = ProductReturn::create(['return_number' => 'RET-SAFETY', 'order_id' => $order->id, 'customer_id' => $customer->id, 'vendor_id' => $vendor->id,
            'return_type' => 'return', 'reason' => 'synthetic', 'status' => 'approved_by_vendor', 'requested_refund_amount' => $approved, 'approved_refund_amount' => $approved]);
        $a = $return->items()->create(['order_item_id' => $orderItem->id, 'product_id' => $product->id, 'product_name' => 'Synthetic A', 'quantity' => 1, 'unit_price' => 50, 'line_total' => 50]);
        $b = $return->items()->create(['order_item_id' => $orderItem->id, 'product_id' => $product->id, 'product_name' => 'Synthetic B', 'quantity' => 1, 'unit_price' => 50, 'line_total' => 50]);
        $body = ['inspection_notes' => 'Actual synthetic inspection', 'restock_items' => true, 'initiate_refund' => false,
            'restock_location_id' => $receiving->id, 'item_conditions' => [['id' => $a->id, 'condition' => 'saleable'], ['id' => $b->id, 'condition' => 'damaged']]];
        return compact('user', 'vendor', 'customer', 'product', 'main', 'receiving', 'inactive', 'order', 'return', 'a', 'b', 'body');
    }

    public function test_restock_requires_an_active_owned_physical_location_and_each_line_condition(): void
    {
        $f = $this->fixture();
        Sanctum::actingAs($f['user']);
        $url = '/api/vendor/returns/' . $f['return']->id . '/inspect';
        $missing = $f['body']; unset($missing['restock_location_id'], $missing['item_conditions']);
        $this->postJson($url, $missing)->assertStatus(422)->assertJsonValidationErrors(['restock_location_id', 'item_conditions']);
        $partial = $f['body']; array_pop($partial['item_conditions']);
        $this->postJson($url, $partial)->assertStatus(422);
        $duplicate = $f['body']; $duplicate['item_conditions'][1]['id'] = $f['a']->id;
        $this->postJson($url, $duplicate)->assertStatus(422);
        $inactive = $f['body']; $inactive['restock_location_id'] = $f['inactive']->id;
        $this->postJson($url, $inactive)->assertStatus(422);
        $otherUser = User::factory()->create(['role' => 'vendor', 'status' => 'active']);
        $other = Vendor::create(['user_id' => $otherUser->id, 'store_name' => 'Other', 'status' => 'active']);
        $foreign = InventoryLocation::create(['vendor_id' => $other->id, 'name' => 'Foreign', 'code' => 'FOREIGN', 'type' => 'warehouse', 'city' => 'Test', 'is_default' => true, 'is_active' => true]);
        $cross = $f['body']; $cross['restock_location_id'] = $foreign->id;
        $this->postJson($url, $cross)->assertStatus(422);
        $this->assertSame(8, $f['product']->fresh()->stock_quantity);
        $this->assertSame('approved_by_vendor', $f['return']->fresh()->status);
        $this->postJson($url, $f['body'])->assertOk();
        $this->assertSame(9, $f['product']->fresh()->stock_quantity);
        $this->assertDatabaseHas('inventory_stocks', ['location_id' => $f['main']->id, 'product_id' => $f['product']->id, 'available_quantity' => 5]);
        $this->assertDatabaseHas('inventory_stocks', ['location_id' => $f['receiving']->id, 'product_id' => $f['product']->id, 'available_quantity' => 4]);
        $this->assertDatabaseHas('product_return_items', ['id' => $f['a']->id, 'condition_status' => 'saleable', 'restocked_quantity' => 1]);
        $this->assertDatabaseHas('product_return_items', ['id' => $f['b']->id, 'condition_status' => 'damaged', 'restocked_quantity' => 0]);
        $this->assertDatabaseHas('inventory_movements', ['location_id' => $f['receiving']->id, 'reference_type' => 'product_return', 'reference_id' => $f['return']->id, 'quantity_change' => 1]);
    }

    public function test_approval_requires_an_explicit_refund_amount_not_exceeding_the_request(): void
    {
        $f = $this->fixture(30);
        $f['return']->update(['status' => 'requested', 'approved_refund_amount' => 0]);
        Sanctum::actingAs($f['user']);
        $url = '/api/vendor/returns/' . $f['return']->id . '/decision';
        $body = ['decision' => 'approve', 'notes' => 'Synthetic inspection approval'];
        $this->putJson($url, $body)->assertStatus(422)->assertJsonValidationErrors(['approved_refund_amount']);
        $this->putJson($url, $body + ['approved_refund_amount' => 31])->assertStatus(422);
        $this->putJson($url, $body + ['approved_refund_amount' => 0.001])->assertStatus(422)->assertJsonValidationErrors(['approved_refund_amount']);
        $this->putJson($url, $body + ['approved_refund_amount' => '1e1'])->assertStatus(422)->assertJsonValidationErrors(['approved_refund_amount']);
        $this->assertSame('requested', $f['return']->fresh()->status);
        $this->putJson($url, $body + ['approved_refund_amount' => 0])->assertOk()->assertJsonPath('data.approved_refund_amount', 0);
    }

    public function test_approval_accepts_explicit_amount_with_two_decimal_places(): void
    {
        $f = $this->fixture(30);
        $f['return']->update(['status' => 'requested', 'approved_refund_amount' => 0]);
        Sanctum::actingAs($f['user']);
        $this->putJson('/api/vendor/returns/' . $f['return']->id . '/decision', [
            'decision' => 'approve', 'notes' => 'Synthetic inspection approval', 'approved_refund_amount' => '29.99',
        ])->assertOk()->assertJsonPath('data.approved_refund_amount', 29.99);
        $this->assertSame('29.99', $f['return']->fresh()->approved_refund_amount);
    }

    public function test_no_restock_still_requires_and_records_each_inspected_condition(): void
    {
        $f = $this->fixture();
        Sanctum::actingAs($f['user']);
        $url = '/api/vendor/returns/' . $f['return']->id . '/inspect';
        $body = ['inspection_notes' => 'Both synthetic items are unsuitable', 'restock_items' => false, 'initiate_refund' => false];
        $this->postJson($url, $body)->assertStatus(422)->assertJsonValidationErrors(['item_conditions']);
        $body['item_conditions'] = [['id' => $f['a']->id, 'condition' => 'damaged'], ['id' => $f['b']->id, 'condition' => 'damaged']];
        $this->postJson($url, $body)->assertOk()->assertJsonPath('data.status', 'completed');
        $this->assertSame(8, $f['product']->fresh()->stock_quantity);
        $this->assertDatabaseHas('product_return_items', ['id' => $f['a']->id, 'condition_status' => 'damaged', 'restocked_quantity' => 0]);
        $this->assertDatabaseHas('product_return_items', ['id' => $f['b']->id, 'condition_status' => 'damaged', 'restocked_quantity' => 0]);
        $this->assertDatabaseMissing('inventory_movements', ['reference_type' => 'product_return', 'reference_id' => $f['return']->id]);
    }

    public function test_multiple_successful_payments_require_review_and_roll_back_restock(): void
    {
        $f = $this->fixture(30);
        Sanctum::actingAs($f['user']);
        foreach (['paid', 'refunded'] as $index => $status) {
            Payment::create(['order_id' => $f['order']->id, 'customer_id' => $f['customer']->id,
                'provider' => 'card', 'amount' => 50, 'currency' => 'SAR', 'status' => $status,
                'idempotency_key' => 'synthetic-multiple-' . $index]);
        }
        $body = $f['body']; $body['initiate_refund'] = true;
        $url = '/api/vendor/returns/' . $f['return']->id . '/inspect';
        $this->postJson($url, $body)->assertStatus(409);
        Payment::query()->where('order_id', $f['order']->id)->where('status', 'refunded')->update(['status' => 'paid']);
        $this->postJson($url, $body)->assertStatus(409);
        $this->assertSame(8, $f['product']->fresh()->stock_quantity);
        $this->assertSame('approved_by_vendor', $f['return']->fresh()->status);
        $this->assertSame('unopened', $f['a']->fresh()->condition_status);
        $this->assertDatabaseCount('refund_requests', 0);
        $this->assertDatabaseMissing('inventory_movements', ['reference_type' => 'product_return', 'reference_id' => $f['return']->id]);
    }

    public function test_refund_requires_paid_payment_and_available_balance_and_rolls_back_restock_on_failure(): void
    {
        $f = $this->fixture(30);
        Sanctum::actingAs($f['user']);
        $url = '/api/vendor/returns/' . $f['return']->id . '/inspect';
        $body = $f['body']; $body['initiate_refund'] = true;
        $this->postJson($url, $body)->assertStatus(422);
        $this->assertSame(8, $f['product']->fresh()->stock_quantity);
        $this->assertSame('approved_by_vendor', $f['return']->fresh()->status);
        $this->assertSame('unopened', $f['a']->fresh()->condition_status);
        $this->assertDatabaseCount('refund_requests', 0);
        $payment = Payment::create(['order_id' => $f['order']->id, 'customer_id' => $f['customer']->id, 'provider' => 'card', 'amount' => 100, 'currency' => 'SAR', 'status' => 'pending', 'idempotency_key' => 'synthetic-payment']);
        $this->postJson($url, $body)->assertStatus(422);
        $payment->update(['status' => 'paid']);
        $other = User::factory()->create(['role' => 'admin', 'status' => 'active']);
        RefundRequest::create(['payment_id' => $payment->id, 'requested_by' => $other->id, 'idempotency_key' => 'synthetic-prior', 'amount' => 80, 'reason' => 'Synthetic', 'status' => 'pending_approval']);
        $this->postJson($url, $body)->assertStatus(422);
        $this->assertSame(8, $f['product']->fresh()->stock_quantity);
        $this->assertDatabaseCount('refund_requests', 1);
        $f['return']->update(['approved_refund_amount' => 20]);
        $response = $this->postJson($url, $body)->assertOk()->assertJsonPath('data.status', 'refund_initiated');
        $this->assertDatabaseHas('refund_requests', ['id' => $response->json('data.refund_request_id'), 'payment_id' => $payment->id, 'amount' => 20, 'status' => 'pending_approval']);
        $this->assertSame(9, $f['product']->fresh()->stock_quantity);
        $this->assertDatabaseCount('refund_requests', 2);
    }
}
