<?php

declare(strict_types=1);

namespace App\Http\Resources;

use App\Models\Favorite;
use App\Models\Product;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class ProductResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'type' => 'product',
            'name' => $this->name,
            'description' => $this->description,
            'price' => (float) $this->price,
            'compare_at_price' => $this->isPromotionActive() ? (float) $this->compare_at_price : null,
            'promotion_starts_at' => $this->promotion_starts_at?->toIso8601String(),
            'promotion_ends_at' => $this->promotion_ends_at?->toIso8601String(),
            'is_promotion_active' => $this->isPromotionActive(),
            'currency' => $this->currency,
            'image_url' => $this->image_url,
            'model_3d_url' => $this->model_3d_url,
            'images' => $this->images ?: array_values(array_filter([$this->image_url])),
            'specifications' => $this->specifications ?: [],
            'variants' => $this->whenLoaded('variants', fn (): array => $this->variants->map(static fn ($variant): array => [
                'id' => $variant->id,
                'name' => $variant->name,
                'value' => $variant->value,
                'sku' => $variant->sku,
                'price' => $variant->price !== null ? (float) $variant->price : null,
                'stock_quantity' => (int) $variant->stock_quantity,
                'image_url' => $variant->image_url,
                'is_active' => (bool) $variant->is_active,
            ])->values()->all()),
            'sku' => $this->sku,
            'stock_quantity' => (int) $this->stock_quantity,
            'in_stock' => (int) $this->stock_quantity > 0,
            'rating' => (float) $this->rating,
            'reviews_count' => (int) $this->reviews_count,
            'sales_quantity' => $this->when(isset($this->sales_quantity), (int) ($this->sales_quantity ?? 0)),
            'is_best_seller' => (bool) ($this->getAttribute('is_best_seller') ?? false),
            'is_favorite' => $request->user() ? Favorite::query()->where(['customer_id' => $request->user()->id, 'favoritable_type' => Product::class, 'favoritable_id' => $this->id])->exists() : false,
            'brand' => $this->brand,
            'city' => $this->vendor?->city,
            'vendor' => [
                'id' => $this->vendor?->id,
                'name' => $this->vendor?->store_name,
                'city' => $this->vendor?->city,
            ],
            'category' => [
                'id' => $this->category?->id,
                'name' => $this->category?->name,
            ],
        ];
    }
}
