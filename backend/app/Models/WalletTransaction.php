<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\MorphTo;

class WalletTransaction extends Model
{
    use HasFactory;
    protected $fillable = ['wallet_id', 'vendor_id', 'type', 'amount', 'balance_after', 'reference_type', 'reference_id', 'status', 'description', 'metadata'];
    protected function casts(): array { return ['amount' => 'decimal:2', 'balance_after' => 'decimal:2', 'metadata' => 'array']; }
    public function wallet(): BelongsTo { return $this->belongsTo(VendorWallet::class, 'wallet_id'); }
    public function vendor(): BelongsTo { return $this->belongsTo(Vendor::class); }
    public function reference(): MorphTo { return $this->morphTo(); }
}
