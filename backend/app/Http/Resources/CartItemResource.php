<?php

declare(strict_types=1);

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class CartItemResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $lineTotal = (float) $this->unit_price * (int) $this->quantity;
        $stock = $this->variant ?? $this->product;
        $available = $stock === null ? 0 : max(0, (int) $stock->stock_quantity - (int) $stock->reserved_quantity);

        return [
            'id' => $this->id,
            'product_id' => $this->product_id,
            // Preserve the public API key while using the existing schema column.
            'variant_id' => $this->product_variant_id,
            'quantity' => (int) $this->quantity,
            'unit_price' => (float) $this->unit_price,
            'line_total' => $lineTotal,
            'product' => new ProductResource($this->whenLoaded('product')),
            'variant' => $this->whenLoaded('variant', fn (): ?array => $this->variant === null ? null : [
                'id' => $this->variant->id,
                'name' => $this->variant->name,
                'value' => $this->variant->value,
                'price' => $this->variant->price !== null ? (float) $this->variant->price : null,
                'stock_quantity' => (int) $this->variant->stock_quantity,
                'image_url' => $this->variant->image_url,
            ]),
            'stock_quantity' => (int) ($this->variant?->stock_quantity ?? $this->product?->stock_quantity ?? 0),
            'available_quantity' => $available,
            'in_stock' => $available >= $this->quantity,
        ];
    }
}
