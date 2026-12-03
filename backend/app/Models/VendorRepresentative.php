<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class VendorRepresentative extends Model
{
    use HasFactory;

    protected $fillable = [
        'vendor_id',
        'full_name',
        'job_title',
        'national_id_type',
        'national_id_masked',
        'national_id_hash',
        'national_id_encrypted',
        'national_id_expiry_date',
        'phone',
        'email',
        'is_owner',
        'authorization_document_id',
    ];

    protected $hidden = [
        'national_id_hash',
        'national_id_encrypted',
    ];

    protected function casts(): array
    {
        return [
            'is_owner' => 'boolean',
            'national_id_expiry_date' => 'date',
        ];
    }

    public function vendor(): BelongsTo
    {
        return $this->belongsTo(Vendor::class);
    }

    public function authorizationDocument(): BelongsTo
    {
        return $this->belongsTo(VendorDocument::class, 'authorization_document_id');
    }
}
