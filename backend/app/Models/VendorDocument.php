<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class VendorDocument extends Model
{
    use HasFactory;

    protected $fillable = [
        'vendor_id',
        'document_type',
        'category_scope',
        'title',
        'document_number',
        'disk',
        'file_path',
        'original_name',
        'mime_type',
        'file_size',
        'checksum_sha256',
        'issue_date',
        'expiry_date',
        'is_mandatory',
        'verification_status',
        'rejection_reason',
        'reviewed_by',
        'reviewed_at',
        'expiry_notified_at',
    ];

    protected function casts(): array
    {
        return [
            'file_size' => 'integer',
            'is_mandatory' => 'boolean',
            'issue_date' => 'date',
            'expiry_date' => 'date',
            'reviewed_at' => 'datetime',
            'expiry_notified_at' => 'datetime',
        ];
    }

    public function vendor(): BelongsTo
    {
        return $this->belongsTo(Vendor::class);
    }

    public function reviewer(): BelongsTo
    {
        return $this->belongsTo(User::class, 'reviewed_by');
    }

    public function isExpired(): bool
    {
        return $this->expiry_date !== null && $this->expiry_date->isPast();
    }

    public function daysUntilExpiry(): ?int
    {
        if ($this->expiry_date === null) {
            return null;
        }
        return (int) now()->startOfDay()->diffInDays($this->expiry_date->startOfDay(), false);
    }
}
