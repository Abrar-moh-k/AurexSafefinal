<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Vendor;

use App\Http\Controllers\Controller;
use App\Models\ChatThread;
use App\Models\Message;
use App\Rules\InternalAttachmentUrl;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Symfony\Component\HttpFoundation\Response;

class ChatController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $vendorId = (int) $request->user()->vendor?->id;
        abort_unless($vendorId > 0, 422, 'لا يوجد متجر مرتبط بالحساب.');
        $threads = ChatThread::query()->with(['customer', 'messages' => fn ($query) => $query->latest('id')->limit(1)])
            ->where('vendor_id', $vendorId)->latest('last_message_at')->paginate(min($request->integer('per_page', 20), 50));
        return response()->json(['success' => true, 'data' => $threads->getCollection()->map(fn (ChatThread $thread): array => $this->threadArray($thread))->values()->all(), 'meta' => ['current_page' => $threads->currentPage(), 'last_page' => $threads->lastPage(), 'per_page' => $threads->perPage(), 'total' => $threads->total()]]);
    }

    public function show(Request $request, int $thread): JsonResponse
    {
        $model = $this->owned($request, $thread)->load(['customer', 'messages']);
        $model->messages()->where('sender_type', 'customer')->where('is_read', false)->update(['is_read' => true]);
        $model->refresh()->load(['customer', 'messages']);
        $model->forceFill(['unread_count' => 0])->save();
        return response()->json(['success' => true, 'data' => $this->threadArray($model, true)]);
    }

    public function storeMessage(Request $request, int $thread): JsonResponse
    {
        $payload = $request->validate(['body' => ['nullable', 'string', 'max:5000'], 'message_type' => ['nullable', 'string', 'in:text,image,file'], 'attachment_url' => ['nullable', 'url', 'max:1000', new InternalAttachmentUrl()], 'attachment_name' => ['nullable', 'string', 'max:255']]);
        $model = $this->owned($request, $thread);
        if (trim((string) ($payload['body'] ?? '')) === '' && empty($payload['attachment_url'])) return response()->json(['success' => false, 'message' => 'نص الرسالة أو المرفق مطلوب.'], Response::HTTP_UNPROCESSABLE_ENTITY);
        $message = DB::transaction(function () use ($model, $request, $payload): Message {
            $message = $model->messages()->create(['sender_type' => 'vendor', 'sender_id' => $request->user()->id, 'body' => trim((string) ($payload['body'] ?? '')) ?: null, 'message_type' => $payload['message_type'] ?? 'text', 'attachment_url' => $payload['attachment_url'] ?? null, 'attachment_name' => $payload['attachment_name'] ?? null, 'is_read' => false, 'sent_at' => now()]);
            $model->forceFill(['last_message_at' => now(), 'last_message_preview' => trim((string) ($payload['body'] ?? '')) ?: 'مرفق جديد', 'unread_count' => ((int) $model->unread_count) + 1])->save();
            DB::table('customer_notifications')->insert(['customer_id' => $model->customer_id, 'order_id' => $model->order_id, 'service_request_id' => $model->service_request_id, 'title' => 'رسالة جديدة من التاجر', 'body' => trim((string) ($payload['body'] ?? '')) ?: 'أرسل التاجر مرفقًا جديدًا.', 'type' => 'chat_message', 'reference_type' => 'chat_thread', 'reference_id' => $model->id, 'created_at' => now(), 'updated_at' => now()]);
            return $message;
        });
        return response()->json(['success' => true, 'data' => $this->messageArray($message)], Response::HTTP_CREATED);
    }

    private function owned(Request $request, int $thread): ChatThread
    {
        $vendorId = (int) $request->user()->vendor?->id;
        return ChatThread::query()->where('vendor_id', $vendorId)->findOrFail($thread);
    }

    private function threadArray(ChatThread $thread, bool $withMessages = false): array
    {
        $data = ['id' => $thread->id, 'customer' => ['id' => $thread->customer?->id, 'name' => $thread->customer?->name, 'phone' => $thread->customer?->phone], 'order_id' => $thread->order_id, 'service_request_id' => $thread->service_request_id, 'unread_count' => (int) $thread->unread_count, 'last_message_at' => $thread->last_message_at?->toIso8601String(), 'last_message_preview' => $thread->last_message_preview];
        if ($withMessages) $data['messages'] = $thread->messages->map(fn (Message $message): array => $this->messageArray($message))->values()->all();
        return $data;
    }

    private function messageArray(Message $message): array
    {
        return ['id' => $message->id, 'sender_type' => $message->sender_type, 'sender_id' => $message->sender_id, 'body' => $message->body, 'message_type' => $message->message_type, 'attachment_url' => $message->attachment_url, 'attachment_name' => $message->attachment_name, 'is_read' => (bool) $message->is_read, 'sent_at' => $message->sent_at?->toIso8601String()];
    }
}
