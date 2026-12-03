<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\Category;
use App\Models\Order;
use App\Models\OrderItem;
use App\Models\Product;
use App\Models\ProductReturn;
use App\Models\ProductReturnItem;
use App\Models\QuoteRequest;
use App\Models\Service;
use App\Models\ServiceRequest;
use App\Models\User;
use App\Models\Vendor;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class VendorOperationsEnterpriseApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_vendor_inventory_rfq_quotations_returns_service_reports_and_packing_slip(): void
    {
        $vendorUser = User::factory()->create(['role' => 'vendor', 'status' => 'active']);
        $vendor = Vendor::create([
            'user_id' => $vendorUser->id,
            'store_name' => 'مؤسسة السلامة المتقدمة',
            'business_type' => 'company',
            'offers_products' => true,
            'offers_services' => true,
            'status' => 'active',
        ]);
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $category = Category::create(['name' => 'معدات الإطفاء', 'slug' => 'fire-fighting', 'type' => 'both', 'is_active' => true]);
        $token = $vendorUser->createToken('ops-test')->plainTextToken;

        // 1. Create product with safety specs & duplicate it
        $prodRes = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/vendor/products', [
                'category_id' => $category->id,
                'name' => 'طفاية حريق بودرة جافة 6 كجم',
                'sku' => 'FE-DP-6KG',
                'brand' => 'SafeGuard',
                'warranty_months' => 24,
                'low_stock_threshold' => 5,
                'safety_certifications' => ['SASO', 'UL'],
                'description' => 'طفاية بودرة جافة معتمدة للمنشآت التجارية والصناعية.',
                'price' => 145,
                'stock_quantity' => 10,
            ])->assertCreated();

        $productId = (int) $prodRes->json('data.id');

        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/vendor/products/' . $productId . '/duplicate')
            ->assertCreated();

        // 2. Multi-location inventory & stock adjustment ledger
        $locRes = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/vendor/inventory/locations', [
                'name' => 'مستودع جدة الإقليمي',
                'code' => 'JED-01',
                'city' => 'جدة',
            ])->assertCreated();
        $locationId = (int) $locRes->json('data.id');

        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/vendor/inventory/adjustments', [
                'product_id' => $productId,
                'location_id' => $locationId,
                'delta' => 8,
                'movement_type' => 'restock',
                'reason' => 'توريد دفعة جديدة',
            ])->assertCreated();

        $this->assertSame(18, Product::findOrFail($productId)->stock_quantity);
        $this->assertDatabaseHas('inventory_movements', [
            'vendor_id' => $vendor->id,
            'product_id' => $productId,
            'movement_type' => 'restock',
            'quantity_change' => 8,
        ]);

        // 3. B2B RFQ & Vendor Quotation
        $rfq = QuoteRequest::create([
            'rfq_number' => 'RFQ-TEST-1001',
            'customer_id' => $customer->id,
            'title' => 'توريد 50 طفاية حريق لمجمع مستودعات',
            'description' => 'مطلوب عرض سعر شامل الضريبة والتوريد خلال أسبوع.',
            'items' => [['item_name' => 'طفاية حريق', 'quantity' => 50]],
            'delivery_city' => 'الرياض',
            'status' => 'open',
        ]);

        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/vendor/rfqs/' . $rfq->id . '/quotations', [
                'validity_days' => 10,
                'delivery_days' => 5,
                'terms_and_conditions' => 'الدفع عند التوريد مع شهادة فحص.',
                'items' => [
                    [
                        'product_id' => $productId,
                        'item_name' => 'طفاية حريق بودرة جافة 6 كجم',
                        'quantity' => 50,
                        'unit_price' => 130,
                    ],
                ],
            ])->assertCreated()
            ->assertJsonPath('data.status', 'submitted');

        // 4. Order packing slip, ready_for_pickup, courier-OTP rule, & Product Return restock
        $order = Order::create([
            'order_number' => 'ORD-ENT-5001',
            'customer_id' => $customer->id,
            'status' => 'accepted',
            'subtotal' => 290,
            'total' => 290,
            'currency' => 'SAR',
            'delivery_address' => ['city' => 'الرياض', 'street' => 'العليا'],
        ]);
        $orderItem = OrderItem::create([
            'order_id' => $order->id,
            'product_id' => $productId,
            'vendor_id' => $vendor->id,
            'product_name' => 'طفاية حريق بودرة جافة 6 كجم',
            'unit_price' => 145,
            'quantity' => 2,
            'line_total' => 290,
        ]);

        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->getJson('/api/vendor/orders/' . $order->id . '/packing-slip')
            ->assertOk()
            ->assertJsonPath('data.order_number', 'ORD-ENT-5001');

        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->putJson('/api/vendor/orders/' . $order->id . '/status', [
                'status' => 'ready_for_pickup',
                'packing_notes' => 'كرتون مقوى رقم 4',
            ])->assertOk()
            ->assertJsonPath('data.status', 'ready_for_pickup');

        // Direct transition to delivered by vendor must remain blocked (422)
        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->putJson('/api/vendor/orders/' . $order->id . '/status', ['status' => 'delivered'])
            ->assertStatus(422);

        // Synthetic fixture: a physical return is permitted only after
        // delivery, so it cannot later be combined with cancellation.
        $order->update(['status' => 'delivered']);
        $return = ProductReturn::create([
            'return_number' => 'RET-ENT-9001',
            'order_id' => $order->id,
            'customer_id' => $customer->id,
            'vendor_id' => $vendor->id,
            'return_type' => 'return',
            'reason' => 'wrong_item',
            'customer_notes' => 'تم طلب مقاس مختلف.',
            'status' => 'requested',
            'requested_refund_amount' => 145,
        ]);
        $returnItem = ProductReturnItem::create([
            'product_return_id' => $return->id,
            'order_item_id' => $orderItem->id,
            'product_id' => $productId,
            'product_name' => 'طفاية حريق بودرة جافة 6 كجم',
            'quantity' => 1,
            'unit_price' => 145,
            'line_total' => 145,
        ]);

        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->putJson('/api/vendor/returns/' . $return->id . '/decision', [
                'decision' => 'approve',
                'notes' => 'يرجى تسليم الصنف بحالته الأصلية.',
                'approved_refund_amount' => 145,
            ])->assertOk();

        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/vendor/returns/' . $return->id . '/inspect', [
                'inspection_notes' => 'تم فحص الصنف المرتجع والتأكد من سلامته.',
                'restock_items' => true,
                'restock_location_id' => $locationId,
                'item_conditions' => [['id' => $returnItem->id, 'condition' => 'saleable']],
                'initiate_refund' => false,
            ])->assertOk();

        // Stock increased by +1 after restock inspection
        $this->assertSame(19, Product::findOrFail($productId)->stock_quantity);

        // 5. Service Request Quote & Site Visit Technical Report
        $service = Service::create([
            'vendor_id' => $vendor->id,
            'category_id' => $category->id,
            'name' => 'صيانة دورية لشبكة الرش الآلي',
            'slug' => 'sprinkler-maintenance',
            'description' => 'فحص وصيانة مضخات وشبكة الرش الآلي.',
            'price' => 850,
            'currency' => 'SAR',
            'availability_status' => 'available',
            'status' => 'approved',
        ]);
        $sr = ServiceRequest::create([
            'request_number' => 'SR-ENT-7001',
            'customer_id' => $customer->id,
            'service_id' => $service->id,
            'vendor_id' => $vendor->id,
            'request_details' => 'فحص ربع سنوي لمبنى إداري من 5 طوابق.',
            'request_status' => 'accepted',
        ]);

        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/vendor/service-requests/' . $sr->id . '/quote', [
                'quoted_price' => 1250,
                'quote_notes' => 'يشمل استبدال صمامات الطابق الثاني.',
                'assigned_technician_name' => 'م. خالد العتيبي',
                'assigned_technician_phone' => '+966501122334',
            ])->assertOk();

        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/vendor/service-requests/' . $sr->id . '/reports', [
                'visit_status' => 'completed',
                'technician_name' => 'م. خالد العتيبي',
                'findings' => 'تم فحص مضخة الجوكي والمضخة الرئيسية عند ضغط 10 بار بنجاح.',
                'actions_taken' => 'تم اختبار الضغط ولوحة الإنذار.',
                'safety_compliance_result' => 'compliant',
                'recommendations' => 'إعادة الفحص الدوري بعد 6 أشهر.',
                'mark_awaiting_confirmation' => true,
            ])->assertCreated();

        $this->assertSame('awaiting_confirmation', $sr->fresh()->request_status);
        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->putJson('/api/vendor/service-requests/' . $sr->id . '/status', ['status' => 'completed'])->assertOk();
        $customerToken = $customer->createToken('customer-service-test')->plainTextToken;
        app('auth')->forgetGuards();
        $this->withHeader('Authorization', 'Bearer ' . $customerToken)
            ->putJson('/api/customer/service-requests/' . $sr->id . '/confirm')->assertOk();
        $this->assertSame('completed', $sr->fresh()->request_status);
        $this->assertTrue((bool) $sr->fresh()->received_confirmation);
    }
}
