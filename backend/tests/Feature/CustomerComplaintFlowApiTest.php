<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\Complaint;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

/**
 * Regression coverage for the customer complaint flow that used to fail
 * silently: extended complaint types, mandatory consent, a real timeline, the
 * detail endpoint, and the unread filter used by the notifications screen.
 */
class CustomerComplaintFlowApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_customer_can_submit_an_extended_complaint_and_read_its_timeline(): void
    {
        $this->seed();
        $customer = User::query()->where('email', 'customer@aurexsafe.test')->firstOrFail();

        $created = $this->actingAs($customer, 'sanctum')
            ->postJson('/api/customer/complaints', [
                'complaint_type' => 'delivery',
                'title' => 'تأخر التوصيل',
                'description' => 'الطلب متأخر عن الموعد المحدد بأكثر من ثلاثة أيام ولم يصل أي تحديث.',
                'preferred_contact' => 'phone',
                'consent' => true,
            ])
            ->assertCreated()
            ->assertJsonPath('data.status', 'pending')
            ->assertJsonPath('data.complaint_type', 'delivery')
            ->assertJsonPath('data.preferred_contact', 'phone');

        $id = (int) $created->json('data.id');
        $this->assertNotEmpty($created->json('data.ticket_number'));

        $this->assertDatabaseHas('complaint_updates', [
            'complaint_id' => $id,
            'status' => 'pending',
        ]);

        $this->actingAs($customer, 'sanctum')
            ->getJson('/api/customer/complaints/' . $id)
            ->assertOk()
            ->assertJsonPath('data.id', $id)
            ->assertJsonCount(1, 'data.updates')
            ->assertJsonPath('data.updates.0.status', 'pending');

        $this->actingAs($customer, 'sanctum')
            ->getJson('/api/customer/complaints')
            ->assertOk()
            ->assertJsonPath('data.0.id', $id);
    }

    public function test_consent_and_supported_type_are_validated(): void
    {
        $this->seed();
        $customer = User::query()->where('email', 'customer@aurexsafe.test')->firstOrFail();

        $this->actingAs($customer, 'sanctum')
            ->postJson('/api/customer/complaints', [
                'complaint_type' => 'delivery',
                'title' => 'تأخر التوصيل',
                'description' => 'وصف كافٍ للمشكلة يوضح التأخر الحاصل في التوصيل.',
            ])
            ->assertStatus(422)
            ->assertJsonValidationErrors(['consent']);

        $this->actingAs($customer, 'sanctum')
            ->postJson('/api/customer/complaints', [
                'complaint_type' => 'not-a-real-type',
                'title' => 'عنوان',
                'description' => 'وصف كافٍ للمشكلة يوضح التأخر الحاصل في التوصيل.',
                'consent' => true,
            ])
            ->assertStatus(422)
            ->assertJsonValidationErrors(['complaint_type']);
    }

    public function test_customer_cannot_read_another_customers_complaint(): void
    {
        $this->seed();
        $customer = User::query()->where('email', 'customer@aurexsafe.test')->firstOrFail();
        $other = User::factory()->create(['role' => 'customer', 'status' => 'active', 'password' => 'password']);

        $complaint = Complaint::query()->create([
            'customer_id' => $other->id,
            'ticket_number' => 'CMP-TEST-0001',
            'complaint_type' => 'other',
            'title' => 'شكوى عميل آخر',
            'description' => 'تفاصيل لا يجب أن تظهر لعميل آخر في النظام.',
            'status' => 'pending',
        ]);

        $this->actingAs($customer, 'sanctum')
            ->getJson('/api/customer/complaints/' . $complaint->id)
            ->assertNotFound();
    }

    public function test_notifications_can_be_filtered_to_unread_only(): void
    {
        $this->seed();
        $customer = User::query()->where('email', 'customer@aurexsafe.test')->firstOrFail();

        $all = $this->actingAs($customer, 'sanctum')
            ->getJson('/api/customer/notifications')
            ->assertOk();

        $unread = $this->actingAs($customer, 'sanctum')
            ->getJson('/api/customer/notifications?unread=1')
            ->assertOk()
            ->assertJsonPath('meta.filter', 'unread');

        $this->assertSame(
            (int) $all->json('meta.unread_count'),
            (int) $unread->json('meta.unread_count')
        );
    }
}
