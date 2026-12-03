<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Service extends Model
{
    use HasFactory;

    protected $fillable = [
        'vendor_id',
        'category_id',
        'name',
        'service_type',
        'pricing_mode',
        'description',
        'price',
        'price_unit',
        'currency',
        'image_url',
        'images',
        'inclusions',
        'requirements',
        'coverage_areas',
        'available_time_slots',
        'duration_minutes',
        'warranty_months',
        'sla_response_hours',
        'max_daily_bookings',
        'emergency_supported',
        'site_visit_required',
        'availability_status',
        'rating',
        'reviews_count',
        'status',
        'status_reason',
        'approved_at',
        'suspended_at',
    ];

    protected function casts(): array
    {
        return [
            'price' => 'decimal:2',
            'images' => 'array',
            'inclusions' => 'array',
            'requirements' => 'array',
            'coverage_areas' => 'array',
            'available_time_slots' => 'array',
            'duration_minutes' => 'integer',
            'warranty_months' => 'integer',
            'sla_response_hours' => 'integer',
            'max_daily_bookings' => 'integer',
            'emergency_supported' => 'boolean',
            'site_visit_required' => 'boolean',
            'rating' => 'decimal:2',
            'reviews_count' => 'integer',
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
     * All categories this service belongs to (primary + additional).
     *
     * The legacy `category_id` column is kept as the primary category for
     * backwards compatibility; [syncCategories] writes both it and the pivot.
     */
    public function categories(): BelongsToMany
    {
        return $this->belongsToMany(Category::class, 'service_categories', 'service_id', 'category_id')
            ->withTimestamps()
            ->withPivot('is_primary')
            ->orderBy('service_categories.is_primary')
            ->orderBy('categories.sort_order');
    }

    /**
     * Replace the service's category set.
     *
     * @param  array<int, int>  $categoryIds
     * @param  int|null  $primaryId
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

    public function serviceRequests(): HasMany
    {
        return $this->hasMany(ServiceRequest::class);
    }
}
