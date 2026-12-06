<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\Category;
use App\Models\Delivery;
use App\Models\Order;
use App\Models\OrderItem;
use App\Models\Product;
use App\Models\Service;
use App\Models\ServiceRequest;
use App\Models\User;
use App\Models\Vendor;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Str;
use Tests\TestCase;

class AdminOperationsApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_admin_can_filter_and_progress_product_order_with_side_effects(): void
    {
        $this->seed();
        $admin = User::query()->where('email', 'admin@aurexsafe.test')->firstOrFail();
        $customer = User::query()->where('email', 'customer@aurexsafe.test')->firstOrFail();
        $vendor = Vendor::query()->firstOrFail();
        $product = Product::query()->where('vendor_id', $vendor->id)->firstOrFail();
        $order = Order::create([
            'customer_id' => $customer->id,
            'order_number' => 'ORD-ADMIN-' . Str::upper(Str::random(8)),
            'status' => 'pending',
            'payment_method' => 'cash_on_delivery',
            'payment_status' => 'pending',
            'subtotal' => 100,
            'shipping_fee' => 20,
            'tax' => 15,
            'discount' => 0,
            'total' => 135,
            'delivery_address' => ['city' => 'صنعاء'],
            'placed_at' => now(),
        ]);
        OrderItem::create([
            'order_id' => $order->id,
            'product_id' => $product->id,
            'vendor_id' => $vendor->id,
            'product_name' => $product->name,
            'unit_price' => 100,
            'quantity' => 1,
            'line_total' => 100,
            'image_url' => $product->image_url,
        ]);
        Delivery::create([
            'order_id' => $order->id,
            'pickup_vendor_id' => $vendor->id,
            'pickup_address' => ['city' => 'صنعاء'],
            'delivery_address' => ['city' => 'صنعاء'],
            'status' => 'unassigned',
            'delivery_fee' => 20,
        ]);

        $token = $admin->createToken('admin-orders-test')->plainTextToken;
        $headers = ['Authorization' => 'Bearer ' . $token];
        $this->withHeaders($headers)->getJson('/api/admin/orders?search=' . urlencode($order->order_number))->assertOk()->assertJsonPath('data.0.order_number', $order->order_number)->assertJsonPath('stats.pending', 1);

        // طلبات المنتجات: التوقف عند shipped نظراً لأن delivered أصبحت حصرياً عبر رمز الـ OTP للمندوب
        foreach (['accepted', 'processing', 'shipped'] as $status) {
            $this->withHeaders($headers)
                ->putJson("/api/admin/orders/{$order->id}/status", ['status' => $status])
                ->assertOk()
                ->assertJsonPath('data.status', $status);
        }

        $this->assertDatabaseHas('activity_logs', ['action' => 'admin.order.status_changed', 'subject_id' => $order->id]);
        $this->assertDatabaseHas('customer_notifications', ['order_id' => $order->id, 'type' => 'order']);
        $this->assertDatabaseHas('vendor_notifications', ['order_id' => $order->id, 'vendor_id' => $vendor->id, 'type' => 'order']);
    }

    public function test_admin_can_cancel_pending_order_and_restore_stock(): void
    {
        $this->seed();
        $admin = User::query()->where('email', 'admin@aurexsafe.test')->firstOrFail();
        $customer = User::query()->where('email', 'customer@aurexsafe.test')->firstOrFail();
        $vendor = Vendor::query()->firstOrFail();
        $product = Product::query()->where('vendor_id', $vendor->id)->firstOrFail();
        $stockBefore = (int) $product->stock_quantity;
        $location = app(\App\Services\VendorInventoryService::class)->ensureDefaultLocation($vendor);
        $this->assertDatabaseHas('inventory_stocks', ['location_id' => $location->id, 'product_id' => $product->id, 'available_quantity' => $stockBefore]);
        $order = Order::create([
            'customer_id' => $customer->id,
            'order_number' => 'ORD-CANCEL-' . Str::upper(Str::random(8)),
            'status' => 'pending',
            'payment_method' => 'cash_on_delivery',
            'payment_status' => 'pending',
            'subtotal' => 50,
            'shipping_fee' => 20,
            'tax' => 7.5,
            'discount' => 0,
            'total' => 77.5,
            'delivery_address' => ['city' => 'تعز'],
            'placed_at' => now(),
        ]);
        $item = OrderItem::create(['order_id' => $order->id, 'product_id' => $product->id, 'vendor_id' => $vendor->id, 'product_name' => $product->name, 'unit_price' => 50, 'quantity' => 2, 'line_total' => 100, 'image_url' => null]);
        \Illuminate\Support\Facades\DB::transaction(fn () => app(\App\Services\OrderInventoryService::class)->consume($item));

        $token = $admin->createToken('admin-order-cancel-test')->plainTextToken;
        $response = $this->withHeader('Authorization', 'Bearer ' . $token)->putJson('/api/admin/orders/' . $order->id . '/status', ['status' => 'cancelled', 'reason' => 'طلب ملغى من الإدارة']);
        $response->assertOk()->assertJsonPath('data.status', 'cancelled');
        $this->assertSame($stockBefore, (int) $product->fresh()->stock_quantity);
        $this->assertDatabaseHas('activity_logs', ['action' => 'admin.order.status_changed', 'subject_id' => $order->id]);
    }

   public function test_admin_can_progress_service_request_and_notify_parties(): void
    {
        $this->seed();
        $admin = User::query()->where('email', 'admin@aurexsafe.test')->firstOrFail();
        $customer = User::query()->where('email', 'customer@aurexsafe.test')->firstOrFail();
        $vendor = Vendor::query()->firstOrFail();
        $service = Service::query()->where('vendor_id', $vendor->id)->firstOrFail();
        $request = ServiceRequest::create([
            'customer_id' => $customer->id,
            'service_id' => $service->id,
            'vendor_id' => $vendor->id,
            'request_number' => 'SRV-ADMIN-' . Str::upper(Str::random(8)),
            'request_details' => 'فحص ميداني شامل للموقع.',
            'request_status' => 'pending',
            'request_date' => now(),
            'scheduled_date' => now()->addDay()->toDateString(),
            'scheduled_time' => '10:00 ص',
            'estimated_duration_minutes' => $service->duration_minutes,
        ]);

        $token = $admin->createToken('admin-service-requests-test')->plainTextToken;
        $headers = ['Authorization' => 'Bearer ' . $token];
        
        $this->withHeaders($headers)
            ->getJson('/api/admin/service-requests?search=' . urlencode($request->request_number))
            ->assertOk()
            ->assertJsonPath('data.0.request_number', $request->request_number)
            ->assertJsonPath('stats.pending', 1);

        // ترقية حالة طلب الخدمة تدريجياً وبحسب مسار الـ State Machine المعتمد في الـ Controller
        foreach (['accepted', 'in_progress', 'awaiting_confirmation', 'completed'] as $status) {
            $this->withHeaders($headers)
                ->putJson('/api/admin/service-requests/' . $request->id . '/status', ['status' => $status])
                ->assertOk()
                ->assertJsonPath('data.request_status', $status);
        }

        $this->assertNotNull($request->fresh()->completed_date);
        $this->assertDatabaseHas('activity_logs', ['action' => 'admin.service_request.status_changed', 'subject_id' => $request->id]);
        $this->assertDatabaseHas('customer_notifications', ['service_request_id' => $request->id, 'type' => 'service_request']);
        $this->assertDatabaseHas('vendor_notifications', ['service_request_id' => $request->id, 'vendor_id' => $vendor->id, 'type' => 'service_request']);
    }

    public function test_moderator_cannot_list_orders_or_service_requests_without_manage_permissions(): void
    {
        $this->seed();
        $moderator = User::factory()->create(['role' => 'admin', 'status' => 'active']);
        $role = \App\Models\Role::query()->where('slug', 'moderator')->firstOrFail();
        $moderator->adminRoles()->attach($role);
        $token = $moderator->createToken('moderator-operations-test')->plainTextToken;
        $headers = ['Authorization' => 'Bearer ' . $token];
        $this->withHeaders($headers)->getJson('/api/admin/orders')->assertForbidden();
        $this->withHeaders($headers)->getJson('/api/admin/service-requests')->assertForbidden();
    }
}
