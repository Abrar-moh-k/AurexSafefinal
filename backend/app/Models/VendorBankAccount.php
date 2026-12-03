<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Facades\Crypt;

class VendorBankAccount extends Model
{
    use HasFactory;

    protected $fillable = [
        'vendor_id',
        'bank_name',
        'beneficiary_name',
        'iban_encrypted',
        'iban_masked',
        'iban_last4',
        'account_number_encrypted',
        'account_number_last4',
        'swift_code',
        'branch_name',
        'currency',
        'bank_certificate_document_id',
        'verification_status',
        'rejection_reason',
        'is_primary',
        'verified_by',
        'verified_at',
    ];

    protected $hidden = [
        'iban_encrypted',
        'account_number_encrypted',
    ];

    protected function casts(): array
    {
        return [
            'is_primary' => 'boolean',
            'verified_at' => 'datetime',
        ];
    }

    public function vendor(): BelongsTo
    {
        return $this->belongsTo(Vendor::class);
    }

    public function certificateDocument(): BelongsTo
    {
        return $this->belongsTo(VendorDocument::class, 'bank_certificate_document_id');
    }

    public function verifier(): BelongsTo
    {
        return $this->belongsTo(User::class, 'verified_by');
    }

    public function decryptedIban(): ?string
    {
        if (empty($this->iban_encrypted)) {
            return null;
        }
        try {
            return Crypt::decryptString($this->iban_encrypted);
        } catch (\Throwable) {
            return null;
        }
    }

    public static function maskIdentifier(string $raw): string
    {
        $clean = preg_replace('/\s+/', '', strtoupper(trim($raw))) ?: '';
        $len = strlen($clean);
        if ($len <= 6) {
            return str_repeat('*', max(0, $len - 2)) . substr($clean, -2);
        }
        return substr($clean, 0, 2) . str_repeat('*', max(4, $len - 6)) . substr($clean, -4);
    }
}
