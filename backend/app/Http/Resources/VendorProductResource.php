<?php

declare(strict_types=1);

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class VendorProductResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $availableQty = $this->availableQuantity();

        return [
            'id' => $this->id,
            'name' => $this->name,
            'subtitle' => $this->subtitle,
            'brand' => $this->brand,
            'model_number' => $this->model_number,
            'barcode' => $this->barcode,
            'unit' => $this->unit ?? 'piece',
            'min_order_quantity' => (int) ($this->min_order_quantity ?? 1),
            'max_order_quantity' => $this->max_order_quantity !== null ? (int) $this->max_order_quantity : null,
            'description' => $this->description,
            'category_id' => $this->category_id,
            'category_name' => $this->category?->name,
            'price' => (float) $this->price,
            'compare_at_price' => $this->isPromotionActive() ? (float) $this->compare_at_price : null,
            'raw_compare_at_price' => $this->compare_at_price !== null ? (float) $this->compare_at_price : null,
            'promotion_starts_at' => $this->promotion_starts_at?->toIso8601String(),
            'promotion_ends_at' => $this->promotion_ends_at?->toIso8601String(),
            'is_promotion_active' => $this->isPromotionActive(),
            'tax_included' => (bool) ($this->tax_included ?? true),
            'currency' => $this->currency ?? 'SAR',
            'model_3d_url' => $this->model_3d_url,
            'catalog_pdf_url' => $this->catalog_pdf_url,
            'certification_pdf_url' => $this->certification_pdf_url,
            'stock_quantity' => (int) $this->stock_quantity,
            'reserved_quantity' => (int) ($this->reserved_quantity ?? 0),
            'available_quantity' => $availableQty,
            'low_stock_threshold' => (int) ($this->low_stock_threshold ?? 5),
            'is_low_stock' => $this->isLowStock(),
            'is_out_of_stock' => $this->isOutOfStock(),
            'track_inventory' => (bool) ($this->track_inventory ?? true),
            'allow_backorder' => (bool) ($this->allow_backorder ?? false),
            'sku' => $this->sku,
            'image_url' => $this->image_url,
            'images' => $this->images ?? [],
            'specifications' => $this->specifications ?? [],
            'safety_certifications' => $this->safety_certifications ?? [],
            'country_of_origin' => $this->country_of_origin,
            'manufacturer_name' => $this->manufacturer_name,
            'inspection_validity_months' => $this->inspection_validity_months !== null ? (int) $this->inspection_validity_months : null,
            'installation_required' => (bool) ($this->installation_required ?? false),
            'warranty_months' => (int) ($this->warranty_months ?? 0),
            'warranty_terms' => $this->warranty_terms,
            'weight_kg' => $this->weight_kg !== null ? (float) $this->weight_kg : null,
            'length_cm' => $this->length_cm !== null ? (float) $this->length_cm : null,
            'width_cm' => $this->width_cm !== null ? (float) $this->width_cm : null,
            'height_cm' => $this->height_cm !== null ? (float) $this->height_cm : null,
            'visibility' => $this->visibility ?? 'visible',
            'rating' => (float) ($this->rating ?? 0),
            'reviews_count' => (int) ($this->reviews_count ?? 0),
            'variants' => $this->whenLoaded('variants', fn (): array => $this->variants->map(static fn ($variant): array => [
                'id' => $variant->id,
                'name' => $variant->name,
                'value' => $variant->value,
                'sku' => $variant->sku,
                'barcode' => $variant->barcode,
                'price' => $variant->price !== null ? (float) $variant->price : null,
                'stock_quantity' => (int) $variant->stock_quantity,
                'reserved_quantity' => (int) ($variant->reserved_quantity ?? 0),
                'low_stock_threshold' => (int) ($variant->low_stock_threshold ?? 3),
                'image_url' => $variant->image_url,
                'is_active' => (bool) $variant->is_active,
            ])->values()->all()),
            'inventory_stocks' => $this->whenLoaded('inventoryStocks', fn (): array => $this->inventoryStocks->map(static fn ($s): array => [
                'id' => $s->id,
                'product_variant_id' => $s->product_variant_id,
                'location_id' => $s->location_id,
                'location_name' => $s->location?->name,
                'available_quantity' => (int) $s->available_quantity,
                'reserved_quantity' => (int) $s->reserved_quantity,
                'damaged_quantity' => (int) $s->damaged_quantity,
            ])->values()->all()),
            'status' => $this->status,
            'status_reason' => $this->status_reason,
            'approved_at' => $this->approved_at?->toIso8601String(),
            'created_at' => $this->created_at?->toIso8601String(),
            'updated_at' => $this->updated_at?->toIso8601String(),
            'available_actions' => $this->actions(),
        ];
    }

    private function actions(): array
    {
        return match ($this->status) {
            'pending' => ['view', 'edit', 'duplicate', 'delete'],
            'approved' => ['view', 'edit', 'duplicate', 'hide', 'adjust_stock'],
            'hidden' => ['view', 'edit', 'duplicate', 'show', 'adjust_stock'],
            'rejected' => ['view', 'edit', 'resubmit', 'delete'],
            'suspended' => ['view'],
            default => ['view', 'edit', 'delete'],
        };
    }
}
