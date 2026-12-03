<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;

class Order extends Model
{
    use HasFactory;

    protected $fillable = [
        'customer_id',
        'order_number',
        'status',
        'payment_method',
        'payment_status',
        'subtotal',
        'shipping_fee',
        'tax',
        'discount',
        'reward_points_earned',
        'reward_points_granted_at',
        'total',
        'delivery_address',
        'notes',
        'packing_notes',
        'vendor_cancellation_reason',
        'placed_at',
        'accepted_at',
        'processing_at',
        'ready_for_pickup_at',
        'shipped_at',
        'delivered_at',
    ];

    protected function casts(): array
    {
        return [
            'subtotal' => 'decimal:2',
            'shipping_fee' => 'decimal:2',
            'tax' => 'decimal:2',
            'discount' => 'decimal:2',
            'reward_points_earned' => 'integer',
            'reward_points_granted_at' => 'datetime',
            'total' => 'decimal:2',
            'delivery_address' => 'array',
            'placed_at' => 'datetime',
            'accepted_at' => 'datetime',
            'processing_at' => 'datetime',
            'ready_for_pickup_at' => 'datetime',
            'shipped_at' => 'datetime',
            'delivered_at' => 'datetime',
        ];
    }

    public function customer(): BelongsTo
    {
        return $this->belongsTo(User::class, 'customer_id');
    }

    public function items(): HasMany
    {
        return $this->hasMany(OrderItem::class);
    }

    public function delivery(): HasOne
    {
        return $this->hasOne(Delivery::class);
    }

    public function productReturns(): HasMany
    {
        return $this->hasMany(ProductReturn::class);
    }
}
