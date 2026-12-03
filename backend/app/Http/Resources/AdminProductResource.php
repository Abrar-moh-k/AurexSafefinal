<?php

declare(strict_types=1);

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class AdminProductResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return ['id' => $this->id, 'name' => $this->name, 'description' => $this->description, 'price' => (float) $this->price, 'compare_at_price' => $this->isPromotionActive() ? (float) $this->compare_at_price : null, 'promotion_starts_at' => $this->promotion_starts_at?->toIso8601String(), 'promotion_ends_at' => $this->promotion_ends_at?->toIso8601String(), 'is_promotion_active' => $this->isPromotionActive(), 'currency' => $this->currency, 'image_url' => $this->image_url, 'model_3d_url' => $this->model_3d_url, 'rating' => (float) $this->rating, 'reviews_count' => $this->reviews_count, 'stock_quantity' => $this->stock_quantity, 'sku' => $this->sku, 'status' => $this->status, 'status_reason' => $this->status_reason, 'approved_at' => $this->approved_at?->toIso8601String(), 'suspended_at' => $this->suspended_at?->toIso8601String(), 'created_at' => $this->created_at?->toIso8601String(), 'vendor' => $this->whenLoaded('vendor', fn (): ?array => $this->vendor === null ? null : ['id' => $this->vendor->id, 'store_name' => $this->vendor->store_name, 'status' => $this->vendor->status, 'user_name' => $this->vendor->user?->name]), 'category' => $this->whenLoaded('category', fn (): ?array => $this->category === null ? null : ['id' => $this->category->id, 'name' => $this->category->name]), 'variants' => $this->whenLoaded('variants', fn (): array => $this->variants->map(static fn ($variant): array => ['id' => $variant->id, 'name' => $variant->name, 'value' => $variant->value, 'sku' => $variant->sku, 'price' => $variant->price !== null ? (float) $variant->price : null, 'stock_quantity' => (int) $variant->stock_quantity, 'image_url' => $variant->image_url, 'is_active' => (bool) $variant->is_active])->values()->all())];
    }
}
