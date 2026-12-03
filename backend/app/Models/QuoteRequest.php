<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class QuoteRequest extends Model
{
    use HasFactory;

    protected $fillable = [
        'rfq_number',
        'customer_id',
        'target_vendor_id',
        'category_id',
        'title',
        'organization_name',
        'description',
        'items',
        'attachments',
        'delivery_city',
        'delivery_address',
        'required_by_date',
        'budget_estimate',
        'currency',
        'status',
    ];

    protected function casts(): array
    {
        return [
            'items' => 'array',
            'attachments' => 'array',
            'required_by_date' => 'date',
            'budget_estimate' => 'decimal:2',
        ];
    }

    public function customer(): BelongsTo
    {
        return $this->belongsTo(User::class, 'customer_id');
    }

    public function targetVendor(): BelongsTo
    {
        return $this->belongsTo(Vendor::class, 'target_vendor_id');
    }

    public function category(): BelongsTo
    {
        return $this->belongsTo(Category::class);
    }

    public function quotations(): HasMany
    {
        return $this->hasMany(VendorQuotation::class);
    }
}
