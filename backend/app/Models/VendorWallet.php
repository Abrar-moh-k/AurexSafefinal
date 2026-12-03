<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class VendorWallet extends Model
{
    use HasFactory;
    protected $fillable = ['vendor_id', 'balance', 'pending_balance', 'lifetime_earnings', 'total_withdrawn', 'currency', 'status'];
    protected function casts(): array { return ['balance' => 'decimal:2', 'pending_balance' => 'decimal:2', 'lifetime_earnings' => 'decimal:2', 'total_withdrawn' => 'decimal:2']; }
    public function vendor(): BelongsTo { return $this->belongsTo(Vendor::class); }
    public function transactions(): HasMany { return $this->hasMany(WalletTransaction::class, 'wallet_id'); }
}
