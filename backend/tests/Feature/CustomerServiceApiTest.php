<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\Category;
use App\Models\Service;
use App\Models\User;
use App\Models\Vendor;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class CustomerServiceApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_customer_can_request_track_and_confirm_a_service(): void
    {
        $customer = User::factory()->create([
            'role' => 'customer',
            'status' => 'active',
            'phone' => '772222222',
            'address_governorate' => 'صنعاء',
            'address_city' => 'السبعين',
        ]);
        $vendorUser = User::factory()->create([
            'role' => 'vendor',
            'status' => 'active',
            'phone' => '773333333',
        ]);
        $vendor = Vendor::create([
            'user_id' => $vendorUser->id,
            'store_name' => 'Service Test Store',
            'status' => 'active',
        ]);
        $category = Category::create([
            'name' => 'Service Test Category',
            'icon' => 'security',
            'status' => 'active',
        ]);
        $service = Service::create([
            'vendor_id' => $vendor->id,
            'category_id' => $category->id,
            'name' => 'Service Test Installation',
            'description' => 'A dynamic service used by the service request test.',
            'price' => 350,
            'price_unit' => 'per system',
            'currency' => 'SAR',
            'image_url' => 'https://placehold.co/100',
            'images' => ['https://placehold.co/100', 'https://placehold.co/101'],
            'inclusions' => ['Inspection', 'Installation'],
            'coverage_areas' => ['صنعاء', 'تعز'],
            'available_time_slots' => ['10:00 ص'],
            'duration_minutes' => 150,
            'warranty_months' => 12,
            'availability_status' => 'available',
            'rating' => 4.8,
            'reviews_count' => 132,
            'status' => 'approved',
        ]);

        $this->actingAs($customer, 'sanctum')
            ->getJson("/api/customer/services/{$service->id}")
            ->assertOk()
            ->assertJsonPath('data.service.name', 'Service Test Installation')
            ->assertJsonPath('data.service.duration_minutes', 150)
            ->assertJsonPath('data.service.inclusions.0', 'Inspection')
            ->assertJsonPath('data.service.vendor.name', 'Service Test Store');

        $create = $this->actingAs($customer, 'sanctum')
            ->postJson('/api/customer/service-requests', [
                'service_id' => $service->id,
                'request_details' => 'أحتاج إلى تركيب نظام كاميرات في الطابق الأول مع تمديد الأسلاك.',
                'scheduled_date' => now()->addDays(3)->toDateString(),
                'scheduled_time' => '10:00 ص',
            ])
            ->assertCreated()
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.request_status', 'pending')
            ->assertJsonPath('data.status_label', 'قيد المراجعة')
            ->assertJsonPath('data.service.name', 'Service Test Installation')
            ->assertJsonCount(5, 'data.status_steps');

        $requestId = $create->json('data.id');
        $this->assertNotEmpty($requestId);
        $this->assertDatabaseHas('customer_notifications', ['service_request_id' => $requestId, 'type' => 'service_request']);
        $this->assertDatabaseHas('vendor_notifications', ['service_request_id' => $requestId, 'type' => 'service_request']);

        $this->actingAs($customer, 'sanctum')
            ->getJson("/api/customer/service-requests/{$requestId}")
            ->assertOk()
            ->assertJsonPath('data.request_number', $create->json('data.request_number'))
            ->assertJsonPath('data.customer.address.city', 'السبعين');

        $this->actingAs($vendorUser, 'sanctum')
            ->putJson("/api/vendor/service-requests/{$requestId}/status", [
                'status' => 'completed',
                'scheduled_date' => now()->addDays(3)->toDateString(),
                'scheduled_time' => '10:00 ص',
                'estimated_arrival_minutes' => 30,
                'technician_name' => 'أحمد محمد',
                'technician_phone' => '774444444',
            ])
            ->assertOk()
            ->assertJsonPath('data.request_status', 'completed')
            ->assertJsonPath('data.technician.name', 'أحمد محمد');

        $this->actingAs($customer, 'sanctum')
            ->getJson("/api/customer/service-requests/{$requestId}/status")
            ->assertOk()
            ->assertJsonPath('data.request_status', 'completed')
            ->assertJsonPath('data.status_label', 'مكتمل');

        $this->actingAs($customer, 'sanctum')
            ->putJson("/api/customer/service-requests/{$requestId}/confirm")
            ->assertOk()
            ->assertJsonPath('data.received_confirmation', true);

        $this->assertDatabaseHas('service_requests', [
            'id' => $requestId,
            'request_status' => 'completed',
            'received_confirmation' => true,
        ]);
    }
}
