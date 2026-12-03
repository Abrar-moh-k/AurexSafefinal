<?php

declare(strict_types=1);

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class AdminServiceRequestResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $status = (string) $this->request_status;

        return [
            'id' => $this->id,
            'request_number' => $this->request_number,
            'request_status' => $status,
            'status_label' => self::statusLabel($status),
            'request_details' => $this->request_details,
            'request_date' => $this->request_date?->toIso8601String(),
            'scheduled_date' => $this->scheduled_date?->toDateString(),
            'scheduled_time' => $this->scheduled_time,
            'completed_date' => $this->completed_date?->toIso8601String(),
            'estimated_duration_minutes' => $this->estimated_duration_minutes ?? $this->service?->duration_minutes,
            'estimated_arrival_minutes' => $this->estimated_arrival_minutes,
            'technician' => [
                'name' => $this->technician_name,
                'phone' => $this->technician_phone,
                'avatar_url' => $this->technician_avatar_url,
            ],
            'received_confirmation' => (bool) $this->received_confirmation,
            'confirmed_at' => $this->confirmed_at?->toIso8601String(),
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
            'service' => [
                'id' => $this->service?->id,
                'name' => $this->service?->name,
                'price' => (float) ($this->service?->price ?? 0),
                'currency' => $this->service?->currency,
                'duration_minutes' => $this->service?->duration_minutes,
                'category' => $this->service?->category?->name,
            ],
            'updated_at' => $this->updated_at?->toIso8601String(),
        ];
    }

    public static function statusLabel(string $status): string
    {
        return match ($status) {
            'accepted' => 'مقبول',
            'in_progress' => 'قيد التنفيذ',
            'awaiting_confirmation' => 'بانتظار تأكيد العميل',
            'completed' => 'مكتمل',
            'cancelled' => 'ملغي',
            default => 'قيد المراجعة',
        };
    }
}
