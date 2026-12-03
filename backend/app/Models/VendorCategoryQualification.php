<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class VendorCategoryQualification extends Model
{
    use HasFactory;

    protected $fillable = [
        'vendor_id',
        'category_id',
        'scope_type',
        'status',
        'certificate_document_id',
        'notes',
        'rejection_reason',
        'reviewed_by',
        'reviewed_at',
    ];

    protected function casts(): array
    {
        return [
            'reviewed_at' => 'datetime',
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

    public function certificateDocument(): BelongsTo
    {
        return $this->belongsTo(VendorDocument::class, 'certificate_document_id');
    }
}
