<?php

declare(strict_types=1);

namespace App\Http\Resources;

use App\Models\DeliveryEarning;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin DeliveryEarning */
class DeliveryEarningResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'delivery_id' => $this->delivery_id,
            'order_number' => $this->delivery?->order?->order_number,
            'zone' => $this->delivery?->delivery_address['city'] ?? null,
            'amount' => (float) $this->amount,
            'commission_amount' => (float) ($this->commission_amount ?? 0),
            'bonus_amount' => (float) ($this->bonus_amount ?? 0),
            'deduction_amount' => (float) ($this->deduction_amount ?? 0),
            'net_amount' => $this->resolvedNetAmount(),
            'status' => $this->status,
            'status_label' => match ($this->status) {
                'paid' => 'مدفوع',
                'pending' => 'مستحق',
                default => (string) $this->status,
            },
            'paid_at' => $this->paid_at?->toIso8601String(),
            'created_at' => $this->created_at?->toIso8601String(),
        ];
    }
}
