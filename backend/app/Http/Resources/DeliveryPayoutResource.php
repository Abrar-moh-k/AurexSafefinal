<?php

declare(strict_types=1);

namespace App\Http\Resources;

use App\Models\DeliveryPayout;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin DeliveryPayout */
class DeliveryPayoutResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'amount' => (float) $this->amount,
            'fee' => (float) $this->fee,
            'net_amount' => (float) $this->net_amount,
            'payment_method' => $this->payment_method,
            'reference' => $this->reference,
            'status' => $this->status,
            'status_label' => match ($this->status) {
                'pending' => 'قيد المراجعة',
                'processing' => 'قيد التحويل',
                'paid', 'completed' => 'تم التحويل',
                'failed' => 'فشل التحويل',
                'rejected' => 'مرفوض',
                default => (string) $this->status,
            },
            'failure_reason' => $this->failure_reason,
            'requested_at' => $this->requested_at?->toIso8601String(),
            'processed_at' => $this->processed_at?->toIso8601String(),
        ];
    }
}
