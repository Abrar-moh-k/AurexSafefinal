<?php

declare(strict_types=1);

namespace App\Http\Resources;

use Illuminate\Http\Resources\Json\JsonResource;

class AdminPaymentResource extends JsonResource
{
    public function toArray($request): array
    {
        $vendors = $this->order?->items?->map(fn ($item) => $item->product?->vendor?->store_name)->filter()->unique()->values()->all() ?? [];
        return [
            'id' => $this->id,
            'order_id' => $this->order_id,
            'order_number' => $this->order?->order_number,
            'customer' => $this->customer ? ['id' => $this->customer->id, 'name' => $this->customer->name, 'email' => $this->customer->email, 'phone' => $this->customer->phone] : null,
            'vendor_names' => $vendors,
            'provider' => $this->provider,
            'provider_payment_id' => $this->provider_payment_id,
            'amount' => (float) $this->amount,
            'currency' => $this->currency,
            'status' => $this->status,
            'status_label' => $this->statusLabel((string) $this->status),
            'failure_code' => $this->failure_code,
            'payment_proof_url' => $this->payment_proof_url,
            'verified_by' => $this->verified_by,
            'verified_at' => $this->verified_at?->toIso8601String(),
            'verification_note' => $this->verification_note,
            'paid_at' => $this->paid_at?->toIso8601String(),
            'created_at' => $this->created_at?->toIso8601String(),
            'order_total' => $this->order ? (float) $this->order->total : null,
            'order_status' => $this->order?->status,
        ];
    }

    private function statusLabel(string $status): string
    {
        return ['initiated' => 'بدأت العملية', 'pending' => 'معلقة', 'paid' => 'مدفوعة', 'failed' => 'فشلت', 'cancelled' => 'ملغاة', 'refunded' => 'مستردة'][$status] ?? $status;
    }
}
