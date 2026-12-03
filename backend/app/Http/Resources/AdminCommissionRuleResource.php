<?php

declare(strict_types=1);

namespace App\Http\Resources;

use Illuminate\Http\Resources\Json\JsonResource;

class AdminCommissionRuleResource extends JsonResource
{
    public function toArray($request): array
    {
        return ['id' => $this->id, 'name' => $this->name, 'scope_type' => $this->scope_type, 'category' => $this->category ? ['id' => $this->category->id, 'name' => $this->category->name] : null, 'vendor' => $this->vendor ? ['id' => $this->vendor->id, 'store_name' => $this->vendor->store_name] : null, 'product_rate' => (float) $this->product_rate, 'service_rate' => (float) $this->service_rate, 'status' => $this->status, 'effective_from' => $this->effective_from?->toDateString(), 'effective_to' => $this->effective_to?->toDateString(), 'created_at' => $this->created_at?->toIso8601String()];
    }
}
