<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Category extends Model
{
    use HasFactory;

    public const TYPE_SECTION = 'section';
    public const TYPE_CATEGORY = 'category';
    public const TYPE_DETAIL = 'detail';

    public const TYPES = [self::TYPE_SECTION, self::TYPE_CATEGORY, self::TYPE_DETAIL];

    protected $fillable = [
        'name',
        'name_en',
        'icon',
        'description',
        'description_en',
        'parent_id',
        'category_type',
        'level',
        'image',
        'status',
        'sort_order',
    ];

    protected function casts(): array
    {
        return [
            'level' => 'integer',
        ];
    }

    public function parent(): BelongsTo
    {
        return $this->belongsTo(Category::class, 'parent_id');
    }

    public function children(): HasMany
    {
        return $this->hasMany(Category::class, 'parent_id')->orderBy('sort_order')->orderBy('name');
    }

    public function products(): HasMany
    {
        return $this->hasMany(Product::class);
    }

    public function services(): HasMany
    {
        return $this->hasMany(Service::class);
    }

    public function productLinks(): BelongsToMany
    {
        return $this->belongsToMany(Product::class, 'product_categories', 'category_id', 'product_id')
            ->withTimestamps()
            ->withPivot('is_primary');
    }

    public function serviceLinks(): BelongsToMany
    {
        return $this->belongsToMany(Service::class, 'service_categories', 'category_id', 'service_id')
            ->withTimestamps()
            ->withPivot('is_primary');
    }

    /** Resolve the display name for the requested locale (ar fallback). */
    public function displayName(string $locale = 'ar'): string
    {
        if ($locale === 'en' && !empty($this->name_en)) {
            return $this->name_en;
        }

        return $this->name;
    }

    /** Resolve the description for the requested locale (ar fallback). */
    public function displayDescription(string $locale = 'ar'): ?string
    {
        if ($locale === 'en' && !empty($this->description_en)) {
            return $this->description_en;
        }

        return $this->description;
    }

    public function isSection(): bool
    {
        return $this->category_type === self::TYPE_SECTION;
    }

    public function isCategory(): bool
    {
        return $this->category_type === self::TYPE_CATEGORY;
    }

    public function isDetail(): bool
    {
        return $this->category_type === self::TYPE_DETAIL;
    }
}
