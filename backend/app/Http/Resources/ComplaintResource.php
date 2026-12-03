<?php

declare(strict_types=1);

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class ComplaintResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'ticket_number' => $this->ticket_number,
            'complaint_type' => $this->complaint_type,
            'complaint_type_label' => self::typeLabel((string) $this->complaint_type),
            'title' => $this->title,
            'description' => $this->description,
            'preferred_contact' => $this->preferred_contact,
            'attachment_url' => $this->attachment_url,
            'attachment_name' => $this->attachment_name,
            'status' => $this->status,
            'status_label' => self::statusLabel($this->status),
            'resolution' => $this->resolution,
            'order_id' => $this->order_id,
            'service_request_id' => $this->service_request_id,
            'order_number' => $this->order?->order_number,
            'service_request_number' => $this->serviceRequest?->request_number,
            'vendor_id' => $this->vendor_id,
            'created_at' => $this->created_at?->toIso8601String(),
            'updated_at' => $this->updated_at?->toIso8601String(),
            'reviewed_at' => $this->reviewed_at?->toIso8601String(),
            'updates' => $this->whenLoaded('updates', fn () => $this->updates->map(static fn ($update): array => [
                'id' => $update->id,
                'status' => $update->status,
                'status_label' => self::statusLabel((string) $update->status),
                'note' => $update->note,
                'actor_type' => $update->actor_type,
                'created_at' => $update->created_at?->toIso8601String(),
            ])->values()->all()),
        ];
    }

    public static function statusLabel(string $status): string
    {
        return match ($status) {
            'under_review' => 'قيد المراجعة',
            'resolved' => 'تم الحل',
            'rejected' => 'مرفوضة',
            default => 'قيد الانتظار',
        };
    }

    public static function typeLabel(string $type): string
    {
        return match ($type) {
            'product' => 'مشكلة في منتج',
            'service' => 'مشكلة في خدمة',
            'delivery' => 'تأخر في التوصيل',
            'courier' => 'مشكلة مع المندوب',
            'payment' => 'مشكلة في الدفع',
            'vendor' => 'مشكلة مع التاجر',
            'technical' => 'مشكلة تقنية',
            'account' => 'مشكلة في الحساب',
            default => 'شكوى أخرى',
        };
    }
}
