<?php

declare(strict_types=1);

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class ServiceRequestResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $statuses = ['pending', 'accepted', 'in_progress', 'awaiting_confirmation', 'completed'];
        $currentStatus = $this->request_status;
        $currentIndex = array_search($currentStatus, $statuses, true);
        $currentIndex = $currentIndex === false ? 0 : $currentIndex;
        $isCancelled = $currentStatus === 'cancelled';
        $service = $this->service;
        $vendor = $this->vendor;

        return [
            'id' => $this->id,
            'request_number' => $this->request_number,
            'request_status' => $currentStatus,
            'status_label' => self::statusLabel($currentStatus),
            'status_steps' => collect($statuses)->map(static function (string $status, int $index) use ($currentIndex, $isCancelled): array {
                return [
                    'key' => $status,
                    'label' => self::statusLabel($status),
                    'completed' => !$isCancelled && $index <= $currentIndex,
                    'current' => !$isCancelled && $index === $currentIndex,
                ];
            })->values()->all(),
            'is_cancelled' => $isCancelled,
            'received_confirmation' => (bool) $this->received_confirmation,
            'request_details' => $this->request_details,
            'site_city' => $this->site_city,
            'site_address' => $this->site_address,
            'quoted_price' => $this->quoted_price !== null ? (float) $this->quoted_price : null,
            'quote_notes' => $this->quote_notes,
            'quote_status' => $this->quote_status ?? 'not_required',
            'rejection_reason' => $this->rejection_reason,
            'reschedule_reason' => $this->reschedule_reason,
            'request_date' => $this->request_date?->toIso8601String(),
            'scheduled_date' => $this->scheduled_date?->toDateString(),
            'scheduled_time' => $this->scheduled_time,
            'completed_date' => $this->completed_date?->toIso8601String(),
            'estimated_duration_minutes' => $this->estimated_duration_minutes ?? $service?->duration_minutes,
            'estimated_arrival_minutes' => $this->estimated_arrival_minutes,
            'technician' => [
                'name' => $this->technician_name,
                'avatar_url' => $this->technician_avatar_url,
                'phone' => $this->technician_phone,
            ],
            'visit_reports' => $this->whenLoaded('visitReports', fn (): array => $this->visitReports->map(static fn ($r): array => [
                'id' => $r->id,
                'report_number' => $r->report_number,
                'technician_name' => $r->technician_name,
                'technician_phone' => $r->technician_phone,
                'visit_status' => $r->visit_status,
                'findings' => $r->findings,
                'actions_taken' => $r->actions_taken,
                'recommendations' => $r->recommendations,
                'safety_compliance_result' => $r->safety_compliance_result,
                'next_inspection_due_at' => $r->next_inspection_due_at?->toDateString(),
                'before_images' => $r->before_images ?? [],
                'after_images' => $r->after_images ?? [],
                'report_pdf_url' => $r->report_pdf_url,
                'created_at' => $r->created_at?->toIso8601String(),
            ])->values()->all()),
            'customer' => [
                'id' => $this->customer?->id,
                'name' => $this->customer?->name,
                'phone' => $this->customer?->phone,
                'address' => $this->customer?->deliveryAddress(),
            ],
            'service' => $service ? new ServiceResource($service) : null,
            'vendor' => [
                'id' => $vendor?->id,
                'name' => $vendor?->store_name,
                'logo_url' => $vendor?->logo_url,
                'phone' => $vendor?->user?->phone,
                'rating' => (float) ($vendor?->rating ?? 0),
            ],
        ];
    }

    public static function statusLabel(string $status): string
    {
        return match ($status) {
            'accepted' => 'تم قبول الطلب',
            'in_progress' => 'جاري تنفيذ الخدمة',
            'awaiting_confirmation' => 'بانتظار تأكيد العميل',
            'completed' => 'مكتمل',
            'cancelled' => 'ملغي',
            default => 'قيد المراجعة',
        };
    }
}
