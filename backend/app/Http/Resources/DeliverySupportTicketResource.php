<?php

declare(strict_types=1);

namespace App\Http\Resources;

use App\Models\DeliverySupportMessage;
use App\Models\DeliverySupportTicket;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin DeliverySupportTicket */
class DeliverySupportTicketResource extends JsonResource
{
    public function __construct($resource, private readonly bool $withMessages = false)
    {
        parent::__construct($resource);
    }

    public function toArray(Request $request): array
    {
        $data = [
            'id' => $this->id,
            'ticket_number' => $this->ticket_number,
            'category' => $this->category,
            'category_label' => match ($this->category) {
                'order_issue' => 'مشكلة في التوصيلة',
                'vendor_issue' => 'مشكلة في التاجر',
                'customer_issue' => 'مشكلة مع العميل',
                'unreachable' => 'تعذر الوصول',
                'location_issue' => 'مشكلة في الموقع',
                'payment' => 'مشكلة في الأرباح والدفع',
                'vehicle_issue' => 'مشكلة في المركبة',
                'field_incident' => 'حادث ميداني',
                'app_bug' => 'مشكلة تقنية',
                'account' => 'الحساب',
                'safety' => 'أمان',
                default => 'أخرى',
            },
            'subject' => $this->subject,
            'description' => $this->description,
            'priority' => $this->priority,
            'status' => $this->status,
            'status_label' => match ($this->status) {
                'open' => 'مفتوحة',
                'in_progress' => 'قيد المعالجة',
                'resolved' => 'تم الحل',
                'closed' => 'مغلقة',
                default => (string) $this->status,
            },
            'delivery_id' => $this->delivery_id,
            'resolved_at' => $this->resolved_at?->toIso8601String(),
            'created_at' => $this->created_at?->toIso8601String(),
            'messages_count' => $this->relationLoaded('messages') ? $this->messages->count() : $this->messages()->count(),
        ];

        if ($this->withMessages) {
            $data['messages'] = $this->messages
                ->sortBy('created_at')
                ->map(static fn (DeliverySupportMessage $message): array => [
                    'id' => $message->id,
                    'sender_type' => $message->sender_type,
                    'message' => $message->message,
                    'attachment_url' => $message->attachment_path !== null ? url('storage/' . ltrim((string) $message->attachment_path, '/')) : null,
                    'created_at' => $message->created_at?->toIso8601String(),
                ])
                ->values()
                ->all();
        }

        return $data;
    }
}
