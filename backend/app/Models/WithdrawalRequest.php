<?php

declare(strict_types=1);
namespace App\Models;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
class WithdrawalRequest extends Model
{
    use HasFactory;
    protected $fillable = ['wallet_id','vendor_id','requested_by','reviewed_by','settled_by','idempotency_key','amount','reason','status','provider_reference','review_note','reviewed_at','settled_at'];
    protected function casts(): array { return ['amount' => 'decimal:2', 'reviewed_at' => 'datetime', 'settled_at' => 'datetime']; }
    public function wallet(): BelongsTo { return $this->belongsTo(VendorWallet::class, 'wallet_id'); }
    public function vendor(): BelongsTo { return $this->belongsTo(Vendor::class); }
    public function requester(): BelongsTo { return $this->belongsTo(User::class, 'requested_by'); }
    public function reviewer(): BelongsTo { return $this->belongsTo(User::class, 'reviewed_by'); }
}
