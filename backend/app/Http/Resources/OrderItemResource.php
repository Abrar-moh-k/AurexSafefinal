<?php

declare(strict_types=1);

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class OrderItemResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'product_id' => $this->product_id,
            'variant_id' => $this->variant_id,
            'product_name' => $this->product_name,
            'quantity' => (int) $this->quantity,
            'unit_price' => (float) $this->unit_price,
            'line_total' => (float) $this->line_total,
            'image_url' => $this->image_url,
            'variant' => $this->whenLoaded('variant', fn (): ?array => $this->variant === null ? null : ['id' => $this->variant->id, 'name' => $this->variant->name, 'value' => $this->variant->value]),
            'vendor' => [
                'id' => $this->vendor?->id,
                'name' => $this->vendor?->store_name,
            ],
        ];
    }
}
