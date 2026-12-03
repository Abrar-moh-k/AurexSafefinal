<?php

declare(strict_types=1);

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class AdminComplaintResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $status = (string) $this->status;

        return [
            'id' => $this->id,
            'ticket_number' => $this->ticket_number,
            'complaint_type' => $this->complaint_type,
            'complaint_type_label' => self::typeLabel((string) $this->complaint_type),
            'title' => $this->title,
            'description' => $this->description,
            'attachment_url' => $this->attachment_url,
            'attachment_name' => $this->attachment_name,
            'status' => $status,
            'status_label' => self::statusLabel($status),
            'resolution' => $this->resolution,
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
            'order' => [
                'id' => $this->order?->id,
                'order_number' => $this->order?->order_number,
                'status' => $this->order?->status,
            ],
            'service_request' => [
                'id' => $this->serviceRequest?->id,
                'request_number' => $this->serviceRequest?->request_number,
                'status' => $this->serviceRequest?->request_status,
            ],
            'created_at' => $this->created_at?->toIso8601String(),
            'reviewed_at' => $this->reviewed_at?->toIso8601String(),
            'updated_at' => $this->updated_at?->toIso8601String(),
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
            'product' => 'منتج',
            'service' => 'خدمة',
            'payment' => 'دفع',
            'vendor' => 'تاجر',
            default => 'أخرى',
        };
    }
}
