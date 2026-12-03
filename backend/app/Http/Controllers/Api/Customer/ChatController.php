<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Customer;

use App\Http\Controllers\Controller;
use App\Models\ChatThread;
use App\Models\Message;
use App\Models\Vendor;
use App\Rules\InternalAttachmentUrl;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Symfony\Component\HttpFoundation\Response;

class ChatController extends Controller
{
    public function open(Request $request): JsonResponse
    {
        $payload = $request->validate([
            'vendor_id' => ['required', 'integer', 'exists:vendors,id'],
            'order_id' => ['nullable', 'integer', 'exists:orders,id'],
            'service_request_id' => ['nullable', 'integer', 'exists:service_requests,id'],
        ]);
        $vendor = Vendor::query()->where('status', 'active')->findOrFail($payload['vendor_id']);
        $customerId = $request->user()->id;

        if (!empty($payload['order_id'])) {
            $orderBelongsToCustomer = DB::table('orders')
                ->where('id', $payload['order_id'])
                ->where('customer_id', $customerId)
                ->exists();
            $orderContainsVendor = DB::table('order_items')
                ->where('order_id', $payload['order_id'])
                ->where('vendor_id', $vendor->id)
                ->exists();
            abort_unless($orderBelongsToCustomer && $orderContainsVendor, Response::HTTP_FORBIDDEN);
        }
        if (!empty($payload['service_request_id'])) {
            abort_unless((bool) DB::table('service_requests')
                ->where('id', $payload['service_request_id'])
                ->where('customer_id', $customerId)
                ->where('vendor_id', $vendor->id)
                ->exists(), Response::HTTP_FORBIDDEN);
        }

        $thread = ChatThread::query()->firstOrCreate(
            [
                'customer_id' => $customerId,
                'vendor_id' => $vendor->id,
                'order_id' => $payload['order_id'] ?? null,
                'service_request_id' => $payload['service_request_id'] ?? null,
            ],
            [
                'unread_count' => 0,
                'last_message_at' => now(),
            ],
        );
        $this->markAsRead($thread);
        return $this->threadResponse($thread->fresh(['vendor.user', 'messages']));
    }

    public function show(Request $request, int $thread): JsonResponse
    {
        $model = ChatThread::query()
            ->with(['vendor.user', 'messages'])
            ->where('customer_id', $request->user()->id)
            ->findOrFail($thread);
        $this->markAsRead($model);
        return $this->threadResponse($model->fresh(['vendor.user', 'messages']));
    }

    public function storeMessage(Request $request, int $thread): JsonResponse
    {
        $payload = $request->validate([
            'body' => ['nullable', 'string', 'max:5000'],
            'message_type' => ['nullable', 'string', 'in:text,image,file'],
            'attachment_url' => ['nullable', 'url', 'max:1000', new InternalAttachmentUrl()],
            'attachment_name' => ['nullable', 'string', 'max:255'],
        ]);
        $model = ChatThread::query()->where('customer_id', $request->user()->id)->findOrFail($thread);
        if (trim((string) ($payload['body'] ?? '')) === '' && empty($payload['attachment_url'])) {
            return response()->json(['success' => false, 'message' => 'Message text or an attachment is required.'], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        $message = DB::transaction(function () use ($model, $request, $payload): Message {
            $message = $model->messages()->create([
                'sender_type' => 'customer',
                'sender_id' => $request->user()->id,
                'body' => trim((string) ($payload['body'] ?? '')) ?: null,
                'message_type' => $payload['message_type'] ?? 'text',
                'attachment_url' => $payload['attachment_url'] ?? null,
                'attachment_name' => $payload['attachment_name'] ?? null,
                'is_read' => false,
                'sent_at' => now(),
            ]);
            $model->forceFill([
                'last_message_at' => now(),
                'last_message_preview' => trim((string) ($payload['body'] ?? '')) ?: 'مرفق جديد',
            ])->save();
            DB::table('vendor_notifications')->insert([
                'vendor_id' => $model->vendor_id,
                'order_id' => $model->order_id,
                'service_request_id' => $model->service_request_id,
                'title' => 'رسالة جديدة من العميل',
                'body' => trim((string) ($payload['body'] ?? '')) ?: 'أرسل العميل مرفقًا جديدًا.',
                'type' => 'message',
                'created_at' => now(),
                'updated_at' => now(),
            ]);
            return $message;
        });

        return response()->json([
            'success' => true,
            'data' => $this->messageArray($message),
        ], Response::HTTP_CREATED);
    }

    private function markAsRead(ChatThread $thread): void
    {
        $thread->messages()->where('sender_type', 'vendor')->where('is_read', false)->update(['is_read' => true]);
        $thread->forceFill(['unread_count' => 0])->save();
    }

    private function threadResponse(ChatThread $thread): JsonResponse
    {
        return response()->json([
            'success' => true,
            'data' => [
                'id' => $thread->id,
                'vendor' => [
                    'id' => $thread->vendor?->id,
                    'name' => $thread->vendor?->store_name,
                    'logo_url' => $thread->vendor?->logo_url,
                    'phone' => $thread->vendor?->user?->phone,
                    'online' => true,
                ],
                'order_id' => $thread->order_id,
                'service_request_id' => $thread->service_request_id,
                'unread_count' => (int) $thread->unread_count,
                'messages' => $thread->messages->map(fn (Message $message): array => $this->messageArray($message))->values()->all(),
            ],
        ]);
    }

    private function messageArray(Message $message): array
    {
        return [
            'id' => $message->id,
            'sender_type' => $message->sender_type,
            'sender_id' => $message->sender_id,
            'body' => $message->body,
            'message_type' => $message->message_type,
            'attachment_url' => $message->attachment_url,
            'attachment_name' => $message->attachment_name,
            'is_read' => (bool) $message->is_read,
            'sent_at' => $message->sent_at?->toIso8601String(),
        ];
    }
}
