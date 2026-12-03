<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\User;
use App\Models\Vendor;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class CustomerSupportApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_customer_can_chat_use_chatbot_submit_complaint_and_manage_notifications(): void
    {
        $this->seed();
        $customer = User::query()->where('email', 'customer@aurexsafe.test')->firstOrFail();
        $vendor = Vendor::query()->firstOrFail();

        $open = $this->actingAs($customer, 'sanctum')
            ->postJson('/api/customer/chat/open', ['vendor_id' => $vendor->id])
            ->assertOk()
            ->assertJsonPath('data.vendor.name', $vendor->store_name);
        $threadId = $open->json('data.id');

        $this->actingAs($customer, 'sanctum')
            ->postJson("/api/customer/chat/{$threadId}/messages", ['body' => 'هل المنتج متوفر؟'])
            ->assertCreated()
            ->assertJsonPath('data.body', 'هل المنتج متوفر؟');

        $this->actingAs($customer, 'sanctum')
            ->getJson("/api/customer/chat/{$threadId}")
            ->assertOk()
            ->assertJsonCount(1, 'data.messages');

        $this->actingAs($customer, 'sanctum')
            ->postJson('/api/customer/chatbot', ['message' => 'أريد كاميرات مراقبة'])
            ->assertCreated()
            ->assertJsonPath('data.card_type', 'product')
            ->assertJsonPath('data.intent', 'product_search')
            ->assertJsonPath('data.handoff', false)
            ->assertJsonCount(3, 'data.cards');

        $complaint = $this->actingAs($customer, 'sanctum')
            ->postJson('/api/customer/complaints', [
                'complaint_type' => 'product',
                'title' => 'المنتج لا يعمل',
                'description' => 'وصل المنتج ولكن لم يعمل عند التشغيل وأحتاج إلى متابعة من الإدارة.',
                'consent' => true,
            ])
            ->assertCreated()
            ->assertJsonPath('data.status', 'pending')
            ->assertJsonPath('data.status_label', 'قيد الانتظار');
        $complaintId = $complaint->json('data.id');

        $this->assertDatabaseHas('chatbot_messages', ['sender' => 'bot', 'intent' => 'product_search', 'handoff' => false]);
        $this->assertDatabaseHas('admin_notifications', ['complaint_id' => $complaintId, 'type' => 'complaint']);
        $this->assertDatabaseHas('customer_notifications', ['reference_type' => 'complaint', 'reference_id' => $complaintId]);

        $notifications = $this->actingAs($customer, 'sanctum')
            ->getJson('/api/customer/notifications')
            ->assertOk();
        $complaintNotification = collect($notifications->json('data'))->firstWhere('reference_type', 'complaint');
        $this->assertNotNull($complaintNotification);
        $notificationId = $complaintNotification['id'];

        $this->actingAs($customer, 'sanctum')
            ->putJson("/api/customer/notifications/{$notificationId}/read")
            ->assertOk();
        $this->assertDatabaseHas('customer_notifications', ['id' => $notificationId]);

        $this->actingAs($customer, 'sanctum')
            ->putJson('/api/customer/notifications/read-all')
            ->assertOk();
    }
}
