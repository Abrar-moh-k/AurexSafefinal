<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class VendorOnboardingReview extends Model
{
    use HasFactory;

    protected $fillable = [
        'vendor_id',
        'reviewer_id',
        'action',
        'previous_status',
        'new_status',
        'notes',
        'requested_items',
        'metadata',
    ];

    protected function casts(): array
    {
        return [
            'requested_items' => 'array',
            'metadata' => 'array',
        ];
    }

    public function vendor(): BelongsTo
    {
        return $this->belongsTo(Vendor::class);
    }

    public function reviewer(): BelongsTo
    {
        return $this->belongsTo(User::class, 'reviewer_id');
    }
}
