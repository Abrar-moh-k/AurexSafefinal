<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class DeliveryPayoutAllocation extends Model
{
    protected $fillable = ['delivery_payout_id', 'delivery_earning_id', 'amount'];

    protected function casts(): array
    {
        return ['amount' => 'decimal:2'];
    }

    public function payout(): BelongsTo
    {
        return $this->belongsTo(DeliveryPayout::class, 'delivery_payout_id');
    }

    public function earning(): BelongsTo
    {
        return $this->belongsTo(DeliveryEarning::class, 'delivery_earning_id');
    }
}
