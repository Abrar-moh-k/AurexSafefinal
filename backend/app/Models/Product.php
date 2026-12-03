<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Product extends Model
{
    use HasFactory;

    protected $fillable = [
        'vendor_id',
        'category_id',
        'name',
        'subtitle',
        'brand',
        'model_number',
        'barcode',
        'unit',
        'min_order_quantity',
        'max_order_quantity',
        'description',
        'price',
        'compare_at_price',
        'promotion_starts_at',
        'promotion_ends_at',
        'tax_included',
        'currency',
        'image_url',
        'model_3d_url',
        'catalog_pdf_url',
        'certification_pdf_url',
        'images',
        'specifications',
        'safety_certifications',
        'country_of_origin',
        'manufacturer_name',
        'inspection_validity_months',
        'installation_required',
        'warranty_months',
        'warranty_terms',
        'weight_kg',
        'length_cm',
        'width_cm',
        'height_cm',
        'rating',
        'reviews_count',
        'stock_quantity',
        'reserved_quantity',
        'low_stock_threshold',
        'track_inventory',
        'allow_backorder',
        'sku',
        'visibility',
        'status',
        'status_reason',
        'approved_at',
        'suspended_at',
    ];

    protected function casts(): array
    {
        return [
            'price' => 'decimal:2',
            'compare_at_price' => 'decimal:2',
            'promotion_starts_at' => 'datetime',
            'promotion_ends_at' => 'datetime',
            'tax_included' => 'boolean',
            'rating' => 'decimal:2',
            'reviews_count' => 'integer',
            'stock_quantity' => 'integer',
            'reserved_quantity' => 'integer',
            'low_stock_threshold' => 'integer',
            'min_order_quantity' => 'integer',
            'max_order_quantity' => 'integer',
            'track_inventory' => 'boolean',
            'allow_backorder' => 'boolean',
            'installation_required' => 'boolean',
            'inspection_validity_months' => 'integer',
            'warranty_months' => 'integer',
            'weight_kg' => 'decimal:3',
            'length_cm' => 'decimal:2',
            'width_cm' => 'decimal:2',
            'height_cm' => 'decimal:2',
            'images' => 'array',
            'specifications' => 'array',
            'safety_certifications' => 'array',
            'approved_at' => 'datetime',
            'suspended_at' => 'datetime',
        ];
    }

    public function vendor(): BelongsTo
    {
        return $this->belongsTo(Vendor::class);
    }

    public function category(): BelongsTo
    {
        return $this->belongsTo(Category::class);
    }

    /**
     * All categories this product belongs to (primary + additional).
     *
     * The legacy `category_id` column is kept as the primary category for
     * backwards compatibility; [syncCategories] writes both it and the pivot.
     */
    public function categories(): BelongsToMany
    {
        return $this->belongsToMany(Category::class, 'product_categories', 'product_id', 'category_id')
            ->withTimestamps()
            ->withPivot('is_primary')
            ->orderBy('product_categories.is_primary')
            ->orderBy('categories.sort_order');
    }

    /**
     * Replace the product's category set.
     *
     * @param  array<int, int>  $categoryIds  Category ids (first is primary when
     *                                        [$primaryId] is not given).
     * @param  int|null  $primaryId  Explicit primary category id.
     */
    public function syncCategories(array $categoryIds, ?int $primaryId = null): void
    {
        $ids = array_values(array_unique(array_filter(array_map('intval', $categoryIds))));
        $primary = $primaryId ?? ($ids[0] ?? null);

        $this->categories()->sync(
            $ids->map(static fn (int $id): array => ['category_id' => $id, 'is_primary' => $id === $primary])->all()
        );

        if ($primary !== null && $this->exists) {
            $this->forceFill(['category_id' => $primary])->save();
        } elseif (!$this->exists && $primary !== null) {
            $this->category_id = $primary;
        }
    }

    public function orderItems(): HasMany
    {
        return $this->hasMany(OrderItem::class);
    }

    public function variants(): HasMany
    {
        return $this->hasMany(ProductVariant::class);
    }

    public function inventoryStocks(): HasMany
    {
        return $this->hasMany(InventoryStock::class);
    }

    public function inventoryMovements(): HasMany
    {
        return $this->hasMany(InventoryMovement::class);
    }

    public function availableQuantity(): int
    {
        return max(0, ((int) $this->stock_quantity) - ((int) $this->reserved_quantity));
    }

    public function isLowStock(): bool
    {
        $threshold = (int) ($this->low_stock_threshold ?? 5);
        $available = $this->availableQuantity();
        return $available > 0 && $available <= $threshold;
    }

    public function isOutOfStock(): bool
    {
        return $this->availableQuantity() <= 0;
    }

    public function isPromotionActive(): bool
    {
        if ($this->compare_at_price === null || (float) $this->compare_at_price <= (float) $this->price) {
            return false;
        }

        $now = now();
        return ($this->promotion_starts_at === null || $this->promotion_starts_at->lte($now))
            && ($this->promotion_ends_at === null || $this->promotion_ends_at->gte($now));
    }
}
