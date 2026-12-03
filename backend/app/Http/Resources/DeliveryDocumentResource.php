<?php

declare(strict_types=1);

namespace App\Http\Resources;

use App\Models\DeliveryDocument;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin DeliveryDocument */
class DeliveryDocumentResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'document_type' => $this->document_type,
            'document_type_label' => match ($this->document_type) {
                'national_id' => 'الهوية الوطنية',
                'driver_license' => 'رخصة القيادة',
                'vehicle_registration' => 'ملكية المركبة',
                'vehicle_insurance' => 'تأمين المركبة',
                'profile_photo' => 'الصورة الشخصية',
                'criminal_record' => 'شهادة عدم محكومية',
                default => (string) $this->document_type,
            },
            'document_number' => $this->document_number,
            // A URL is an authenticated API endpoint, never a public disk URL.
            // Clients must send their bearer token to retrieve the document.
            'file_url' => $this->file_path !== null
                ? url(($request->is('api/admin/*') ? 'api/admin/delivery/documents/' : 'api/delivery/documents/') . $this->id . '/download')
                : null,
            'issued_at' => $this->issued_at?->toDateString(),
            'expires_at' => $this->expires_at?->toDateString(),
            'review_status' => $this->review_status,
            'review_status_label' => match ($this->review_status) {
                'approved' => 'معتمدة',
                'rejected' => 'مرفوضة',
                default => 'قيد المراجعة',
            },
            'rejection_reason' => $this->rejection_reason,
            'expires_soon' => $this->expires_at !== null && $this->expires_at->isFuture() && $this->expires_at->lte(now()->addDays(30)),
            'is_expired' => $this->expires_at !== null && $this->expires_at->isPast(),
            'created_at' => $this->created_at?->toIso8601String(),
        ];
    }
}
