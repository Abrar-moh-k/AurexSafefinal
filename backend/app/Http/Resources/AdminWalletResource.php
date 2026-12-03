<?php

declare(strict_types=1);

namespace App\Http\Resources;

use Illuminate\Http\Resources\Json\JsonResource;

class AdminWalletResource extends JsonResource
{
    public function toArray($request): array
    {
        return ['id' => $this->id, 'vendor' => $this->vendor ? ['id' => $this->vendor->id, 'store_name' => $this->vendor->store_name] : null, 'balance' => (float) $this->balance, 'pending_balance' => (float) $this->pending_balance, 'lifetime_earnings' => (float) $this->lifetime_earnings, 'total_withdrawn' => (float) $this->total_withdrawn, 'currency' => $this->currency, 'status' => $this->status, 'created_at' => $this->created_at?->toIso8601String()];
    }
}
