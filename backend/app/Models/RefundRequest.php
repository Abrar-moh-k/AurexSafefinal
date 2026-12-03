<?php

declare(strict_types=1);
namespace App\Models;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
class RefundRequest extends Model
{
    use HasFactory;
    protected $fillable = ['payment_id','requested_by','reviewed_by','settled_by','idempotency_key','amount','reason','status','provider_reference','review_note','reviewed_at','settled_at'];
    protected function casts(): array { return ['amount' => 'decimal:2', 'reviewed_at' => 'datetime', 'settled_at' => 'datetime']; }
    public function payment(): BelongsTo { return $this->belongsTo(Payment::class); }
    public function requester(): BelongsTo { return $this->belongsTo(User::class, 'requested_by'); }
    public function reviewer(): BelongsTo { return $this->belongsTo(User::class, 'reviewed_by'); }
}
