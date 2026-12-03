<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\ChatThread;
use App\Models\Complaint;
use App\Models\Message;
use App\Models\Role;
use App\Models\User;
use App\Models\Vendor;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Tests\TestCase;

class AdminSupportApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_admin_can_review_and_resolve_complaint_with_side_effects(): void
    {
        $this->seed();
        $admin = User::query()->where('email', 'admin@aurexsafe.test')->firstOrFail();
        $customer = User::query()->where('email', 'customer@aurexsafe.test')->firstOrFail();
        $vendor = Vendor::query()->firstOrFail();
        $complaint = Complaint::create([
            'customer_id' => $customer->id,
            'vendor_id' => $vendor->id,
            'ticket_number' => 'CMP-ADMIN-' . Str::upper(Str::random(8)),
            'complaint_type' => 'vendor',
            'title' => 'تأخر في الرد',
            'description' => 'لم يصلني رد على استفساري من التاجر.',
            'status' => 'pending',
        ]);
        DB::table('admin_notifications')->insert(['title' => 'شكوى جديدة', 'body' => 'تحتاج إلى المراجعة.', 'type' => 'complaint', 'complaint_id' => $complaint->id, 'created_at' => now(), 'updated_at' => now()]);

        $token = $admin->createToken('admin-support-test')->plainTextToken;
        $headers = ['Authorization' => 'Bearer ' . $token];
        $this->withHeaders($headers)->getJson('/api/admin/complaints?search=' . urlencode($complaint->ticket_number))->assertOk()->assertJsonPath('data.0.ticket_number', $complaint->ticket_number)->assertJsonPath('stats.pending', 1);
        $this->withHeaders($headers)->putJson('/api/admin/complaints/' . $complaint->id . '/status', ['status' => 'under_review'])->assertOk()->assertJsonPath('data.status', 'under_review');
        $this->withHeaders($headers)->putJson('/api/admin/complaints/' . $complaint->id . '/status', ['status' => 'resolved', 'resolution' => 'تم التواصل مع التاجر ومعالجة المشكلة.'])->assertOk()->assertJsonPath('data.status', 'resolved')->assertJsonPath('data.resolution', 'تم التواصل مع التاجر ومعالجة المشكلة.');

        $this->assertNotNull($complaint->fresh()->reviewed_at);
        $this->assertDatabaseHas('activity_logs', ['action' => 'admin.complaint.status_changed', 'subject_id' => $complaint->id]);
        $this->assertDatabaseHas('customer_notifications', ['reference_type' => 'complaint', 'reference_id' => $complaint->id, 'type' => 'complaint']);
        $this->assertDatabaseHas('vendor_notifications', ['vendor_id' => $vendor->id, 'type' => 'complaint']);
        $this->assertDatabaseHas('admin_notifications', ['complaint_id' => $complaint->id]);
    }

    public function test_admin_can_monitor_chat_threads_and_messages_read_only(): void
    {
        $this->seed();
        $admin = User::query()->where('email', 'admin@aurexsafe.test')->firstOrFail();
        $customer = User::query()->where('email', 'customer@aurexsafe.test')->firstOrFail();
        $vendor = Vendor::query()->firstOrFail();
        $thread = ChatThread::create(['customer_id' => $customer->id, 'vendor_id' => $vendor->id, 'unread_count' => 1, 'last_message_at' => now(), 'last_message_preview' => 'أحتاج إلى مساعدة في الطلب.']);
        Message::create(['chat_thread_id' => $thread->id, 'sender_type' => 'customer', 'sender_id' => $customer->id, 'body' => 'أحتاج إلى مساعدة في الطلب.', 'message_type' => 'text', 'is_read' => false, 'sent_at' => now()]);
        Message::create(['chat_thread_id' => $thread->id, 'sender_type' => 'vendor', 'sender_id' => $vendor->user_id, 'body' => 'سنتابع معك الآن.', 'message_type' => 'text', 'is_read' => true, 'sent_at' => now()->addMinute()]);

        $token = $admin->createToken('admin-chat-test')->plainTextToken;
        $headers = ['Authorization' => 'Bearer ' . $token];
        $unreadThreads = ChatThread::query()->where('unread_count', '>', 0)->count();
        $this->withHeaders($headers)->getJson('/api/admin/chat?unread_only=1')->assertOk()->assertJsonPath('data.0.id', $thread->id)->assertJsonPath('data.0.message_count', 2)->assertJsonPath('stats.unread_threads', $unreadThreads);
        $this->withHeaders($headers)->getJson('/api/admin/chat/' . $thread->id)->assertOk()->assertJsonCount(2, 'data.messages')->assertJsonPath('data.messages.0.sender_label', 'العميل');
    }

    public function test_moderator_cannot_access_complaints_or_chat_without_manage_permission(): void
    {
        $this->seed();
        $moderator = User::factory()->create(['role' => 'admin', 'status' => 'active']);
        $role = Role::query()->where('slug', 'moderator')->firstOrFail();
        $moderator->adminRoles()->attach($role);
        $token = $moderator->createToken('moderator-support-test')->plainTextToken;
        $headers = ['Authorization' => 'Bearer ' . $token];
        $this->withHeaders($headers)->getJson('/api/admin/complaints')->assertForbidden();
        $this->withHeaders($headers)->getJson('/api/admin/chat')->assertForbidden();
    }
}
