<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\Category;
use App\Models\CommissionEntry;
use App\Models\Order;
use App\Models\OrderItem;
use App\Models\Product;
use App\Models\Service;
use App\Models\ServiceRequest;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class VendorReportsApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_vendor_report_returns_dynamic_scoped_kpis_and_csv(): void
    {
        $this->seed();
        [$user, $vendor] = $this->vendor('report-owner@example.com', 'Report Owner');
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $category = Category::query()->firstOrFail();
        $product = Product::create(['vendor_id' => $vendor->id, 'category_id' => $category->id, 'name' => 'تقرير كاميرا', 'description' => 'منتج اختبار التقارير الديناميكية.', 'price' => 120, 'currency' => 'SAR', 'stock_quantity' => 10, 'status' => 'approved']);
        $order = Order::create(['customer_id' => $customer->id, 'order_number' => 'REP-1001', 'status' => 'delivered', 'payment_method' => 'cash_on_delivery', 'payment_status' => 'paid', 'subtotal' => 240, 'shipping_fee' => 0, 'tax' => 0, 'discount' => 0, 'total' => 240, 'delivery_address' => ['city' => 'صنعاء'], 'placed_at' => now()]);
        OrderItem::create(['order_id' => $order->id, 'product_id' => $product->id, 'vendor_id' => $vendor->id, 'product_name' => $product->name, 'unit_price' => 120, 'quantity' => 2, 'line_total' => 240]);
        $service = Service::create(['vendor_id' => $vendor->id, 'category_id' => $category->id, 'name' => 'فحص أمني للتقرير', 'description' => 'خدمة اختبار للتقارير.', 'price' => 300, 'currency' => 'SAR', 'price_unit' => 'per service', 'duration_minutes' => 60, 'status' => 'approved', 'availability_status' => 'available']);
        ServiceRequest::create(['customer_id' => $customer->id, 'service_id' => $service->id, 'vendor_id' => $vendor->id, 'request_number' => 'SR-REP-1001', 'request_details' => 'طلب خدمة اختبار.', 'request_status' => 'completed', 'request_date' => now(), 'completed_date' => now()]);
        CommissionEntry::create(['order_id' => $order->id, 'vendor_id' => $vendor->id, 'gross_amount' => 240, 'commission_rate' => 10, 'platform_amount' => 24, 'vendor_amount' => 216, 'status' => 'paid', 'calculated_at' => now()]);
        $token = $user->createToken('vendor-reports')->plainTextToken;
        $response = $this->withHeader('Authorization', 'Bearer ' . $token)->getJson('/api/vendor/reports?period=30d');
        $response->assertOk()->assertJsonPath('data.kpis.sales_total', 240)->assertJsonPath('data.kpis.orders_total', 1)->assertJsonPath('data.kpis.services_total', 1)->assertJsonPath('data.kpis.commission_total', 24)->assertJsonPath('data.kpis.vendor_earnings', 216);
        $csv = $this->withHeader('Authorization', 'Bearer ' . $token)->get('/api/vendor/reports/export?period=30d');
        $csv->assertOk()->assertHeader('content-type', 'text/csv; charset=UTF-8');
        $this->assertStringContainsString('التاريخ', $csv->streamedContent());
    }

    public function test_vendor_report_does_not_include_another_vendor_data(): void
    {
        $this->seed();
        [$owner, $vendor] = $this->vendor('report-a@example.com', 'Report A');
        [, $otherVendor] = $this->vendor('report-b@example.com', 'Report B');
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $order = Order::create(['customer_id' => $customer->id, 'order_number' => 'REP-2001', 'status' => 'delivered', 'payment_method' => 'cash_on_delivery', 'payment_status' => 'paid', 'subtotal' => 900, 'shipping_fee' => 0, 'tax' => 0, 'discount' => 0, 'total' => 900, 'delivery_address' => ['city' => 'عدن'], 'placed_at' => now()]);
        OrderItem::create(['order_id' => $order->id, 'vendor_id' => $otherVendor->id, 'product_name' => 'بيانات تاجر آخر', 'unit_price' => 900, 'quantity' => 1, 'line_total' => 900]);
        $token = $owner->createToken('vendor-reports-scope')->plainTextToken;
        $this->withHeader('Authorization', 'Bearer ' . $token)->getJson('/api/vendor/reports?period=7d')->assertOk()->assertJsonPath('data.kpis.sales_total', 0)->assertJsonPath('data.kpis.orders_total', 0);
    }

    private function vendor(string $email, string $store): array
    {
        $user = User::factory()->create(['email' => $email, 'role' => 'vendor', 'status' => 'active']);
        $vendor = $user->vendor()->create(['store_name' => $store, 'store_description' => 'متجر اختبار التقارير.', 'business_type' => 'security', 'status' => 'active']);
        return [$user, $vendor];
    }
}
