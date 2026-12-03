<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\ChatThread;
use App\Models\Message;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Tests\TestCase;

class VendorCommunicationApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_vendor_can_read_and_reply_to_customer_chat_and_notify_customer(): void
    {
        $this->seed();
        [$vendorUser, $vendor] = $this->vendor('chat-vendor@example.com');
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $thread = ChatThread::create(['customer_id' => $customer->id, 'vendor_id' => $vendor->id, 'unread_count' => 1, 'last_message_at' => now(), 'last_message_preview' => 'أحتاج مساعدة']);
        Message::create(['chat_thread_id' => $thread->id, 'sender_type' => 'customer', 'sender_id' => $customer->id, 'body' => 'أحتاج مساعدة', 'message_type' => 'text', 'is_read' => false, 'sent_at' => now()]);
        DB::table('vendor_notifications')->insert(['vendor_id' => $vendor->id, 'title' => 'رسالة', 'body' => 'رسالة اختبار', 'type' => 'message', 'created_at' => now(), 'updated_at' => now()]);
        $token = $vendorUser->createToken('vendor-chat')->plainTextToken;
        $headers = ['Authorization' => 'Bearer ' . $token];
        $this->withHeaders($headers)->getJson('/api/vendor/chat')->assertOk()->assertJsonPath('data.0.id', $thread->id);
        $this->withHeaders($headers)->getJson('/api/vendor/chat/' . $thread->id)->assertOk()->assertJsonPath('data.unread_count', 0);
        $this->withHeaders($headers)->postJson('/api/vendor/chat/' . $thread->id . '/messages', ['body' => 'سأتابع طلبك الآن'])->assertCreated()->assertJsonPath('data.sender_type', 'vendor');
        $this->assertDatabaseHas('customer_notifications', ['customer_id' => $customer->id, 'type' => 'chat_message', 'reference_id' => $thread->id]);
        $this->withHeaders($headers)->getJson('/api/vendor/notifications')->assertOk()->assertJsonPath('stats.unread', 1);
        $notificationId = (int) DB::table('vendor_notifications')->where('vendor_id', $vendor->id)->value('id');
        $this->withHeaders($headers)->putJson('/api/vendor/notifications/' . $notificationId . '/read')->assertOk();
        $this->withHeaders($headers)->putJson('/api/vendor/notifications/read-all')->assertOk()->assertJsonPath('success', true);
    }

    public function test_vendor_cannot_access_another_vendors_chat(): void
    {
        $this->seed();
        [$ownerUser, $owner] = $this->vendor('chat-owner@example.com');
        [, $other] = $this->vendor('chat-other@example.com');
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $thread = ChatThread::create(['customer_id' => $customer->id, 'vendor_id' => $owner->id, 'unread_count' => 0]);
        $token = $other->user->createToken('vendor-chat-other')->plainTextToken;
        $this->withHeader('Authorization', 'Bearer ' . $token)->getJson('/api/vendor/chat/' . $thread->id)->assertNotFound();
    }

    public function test_vendor_reply_rejects_an_unknown_message_field_instead_of_silently_dropping_it(): void
    {
        // Regression: the Vendor Flutter app used to post {'message': ...} while this
        // endpoint validates `body`, so every reply failed with 422. The contract is
        // `body`, and anything else must be reported rather than accepted silently.
        $this->seed();
        [$vendorUser, $vendor] = $this->vendor('chat-contract@example.com');
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $thread = ChatThread::create(['customer_id' => $customer->id, 'vendor_id' => $vendor->id, 'unread_count' => 0]);
        $token = $vendorUser->createToken('vendor-chat-contract')->plainTextToken;

        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/vendor/chat/' . $thread->id . '/messages', ['message' => 'نص بمفتاح خاطئ'])
            ->assertStatus(422);

        $this->assertSame(0, $thread->messages()->count());

        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/vendor/chat/' . $thread->id . '/messages', ['body' => 'رسالة بالمفتاح الصحيح'])
            ->assertCreated()
            ->assertJsonPath('data.body', 'رسالة بالمفتاح الصحيح')
            ->assertJsonPath('data.sender_type', 'vendor');
    }

    private function vendor(string $email): array
    {
        $user = User::factory()->create(['email' => $email, 'role' => 'vendor', 'status' => 'active']);
        $vendor = $user->vendor()->create(['store_name' => 'Chat Store', 'store_description' => 'متجر اختبار التواصل.', 'business_type' => 'security', 'status' => 'active']);
        return [$user, $vendor];
    }
}
