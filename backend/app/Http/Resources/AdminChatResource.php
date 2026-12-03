<?php

declare(strict_types=1);

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class AdminChatResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'customer' => [
                'id' => $this->customer?->id,
                'name' => $this->customer?->name,
                'email' => $this->customer?->email,
                'phone' => $this->customer?->phone,
            ],
            'vendor' => [
                'id' => $this->vendor?->id,
                'name' => $this->vendor?->store_name,
                'phone' => $this->vendor?->user?->phone,
            ],
            'order_id' => $this->order_id,
            'order_number' => $this->order?->order_number,
            'service_request_id' => $this->service_request_id,
            'service_request_number' => $this->serviceRequest?->request_number,
            'unread_count' => (int) $this->unread_count,
            'message_count' => (int) ($this->messages_count ?? ($this->relationLoaded('messages') ? $this->messages->count() : 0)),
            'last_message_at' => $this->last_message_at?->toIso8601String(),
            'last_message_preview' => $this->last_message_preview,
            'created_at' => $this->created_at?->toIso8601String(),
            'messages' => $this->whenLoaded('messages', fn () => AdminChatMessageResource::collection($this->messages)),
        ];
    }
}

class AdminChatMessageResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $senderType = (string) $this->sender_type;
        return [
            'id' => $this->id,
            'sender_type' => $senderType,
            'sender_label' => match ($senderType) {
                'customer' => 'العميل',
                'vendor' => 'التاجر',
                'admin' => 'الإدارة',
                default => $senderType,
            },
            'sender_id' => $this->sender_id,
            'body' => $this->body,
            'message_type' => $this->message_type,
            'attachment_url' => $this->attachment_url,
            'attachment_name' => $this->attachment_name,
            'is_read' => (bool) $this->is_read,
            'sent_at' => $this->sent_at?->toIso8601String(),
        ];
    }
}
