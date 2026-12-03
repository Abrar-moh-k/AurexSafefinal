<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class DeliveryEarning extends Model
{
    use HasFactory;

    protected $fillable = [
        'delivery_id',
        'delivery_driver_id',
        'amount',
        'commission_amount',
        'bonus_amount',
        'deduction_amount',
        'net_amount',
        'status',
        'paid_at',
    ];

    protected function casts(): array
    {
        return [
            'amount' => 'decimal:2',
            'commission_amount' => 'decimal:2',
            'bonus_amount' => 'decimal:2',
            'deduction_amount' => 'decimal:2',
            'net_amount' => 'decimal:2',
            'paid_at' => 'datetime',
        ];
    }

    public function resolvedNetAmount(): float
    {
        if ($this->net_amount !== null) {
            return (float) $this->net_amount;
        }

        return round(
            (float) $this->amount
            - (float) ($this->commission_amount ?? 0)
            + (float) ($this->bonus_amount ?? 0)
            - (float) ($this->deduction_amount ?? 0),
            2,
        );
    }

    public function delivery(): BelongsTo
    {
        return $this->belongsTo(Delivery::class);
    }

    public function driver(): BelongsTo
    {
        return $this->belongsTo(DeliveryDriver::class, 'delivery_driver_id');
    }
}
