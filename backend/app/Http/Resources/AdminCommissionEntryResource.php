<?php

declare(strict_types=1);

namespace App\Http\Resources;

use Illuminate\Http\Resources\Json\JsonResource;

class AdminCommissionEntryResource extends JsonResource
{
    public function toArray($request): array
    {
        return ['id' => $this->id, 'order_id' => $this->order_id, 'service_request_id' => $this->service_request_id, 'vendor' => $this->vendor ? ['id' => $this->vendor->id, 'store_name' => $this->vendor->store_name] : null, 'gross_amount' => (float) $this->gross_amount, 'commission_rate' => (float) $this->commission_rate, 'platform_amount' => (float) $this->platform_amount, 'vendor_amount' => (float) $this->vendor_amount, 'status' => $this->status, 'calculated_at' => $this->calculated_at?->toIso8601String(), 'paid_at' => $this->paid_at?->toIso8601String()];
    }
}
