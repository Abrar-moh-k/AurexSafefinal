<?php

declare(strict_types=1);

namespace App\Http\Resources;

use Illuminate\Http\Resources\Json\JsonResource;

class AdminWalletTransactionResource extends JsonResource
{
    public function toArray($request): array
    {
        return ['id' => $this->id, 'wallet_id' => $this->wallet_id, 'vendor_id' => $this->vendor_id, 'type' => $this->type, 'amount' => (float) $this->amount, 'balance_after' => (float) $this->balance_after, 'status' => $this->status, 'description' => $this->description, 'reference_type' => $this->reference_type, 'reference_id' => $this->reference_id, 'created_at' => $this->created_at?->toIso8601String()];
    }
}
