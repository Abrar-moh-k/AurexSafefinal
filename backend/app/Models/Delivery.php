<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;

class Delivery extends Model
{
    use HasFactory;

    public const STATUSES = ['unassigned', 'awaiting_reassignment', 'assigned', 'accepted', 'picking_up', 'picked_up', 'out_for_delivery', 'arrived', 'delivered', 'cancelled', 'failed', 'returned'];

    public const STATUS_UNASSIGNED = 'unassigned';
    public const STATUS_AWAITING_REASSIGNMENT = 'awaiting_reassignment';
    public const STATUS_ASSIGNED = 'assigned';
    public const STATUS_ACCEPTED = 'accepted';
    public const STATUS_DELIVERED = 'delivered';

    protected $fillable = ['order_id', 'delivery_driver_id', 'pickup_vendor_id', 'pickup_address', 'pickup_latitude', 'pickup_longitude', 'delivery_address', 'delivery_latitude', 'delivery_longitude', 'status', 'delivery_fee', 'assigned_at', 'accepted_at', 'picked_up_at', 'out_for_delivery_at', 'arrived_at', 'delivered_at', 'delivery_otp_hash', 'delivery_otp_expires_at', 'delivery_otp_attempts', 'delivery_otp_locked_until'];

    protected function casts(): array
    {
        return ['pickup_address' => 'array', 'delivery_address' => 'array', 'pickup_latitude' => 'decimal:7', 'pickup_longitude' => 'decimal:7', 'delivery_latitude' => 'decimal:7', 'delivery_longitude' => 'decimal:7', 'delivery_fee' => 'decimal:2', 'assigned_at' => 'datetime', 'accepted_at' => 'datetime', 'picked_up_at' => 'datetime', 'out_for_delivery_at' => 'datetime', 'arrived_at' => 'datetime', 'delivered_at' => 'datetime', 'delivery_otp_expires_at' => 'datetime', 'delivery_otp_attempts' => 'integer', 'delivery_otp_locked_until' => 'datetime'];
    }

    public function order(): BelongsTo { return $this->belongsTo(Order::class); }
    public function driver(): BelongsTo { return $this->belongsTo(DeliveryDriver::class, 'delivery_driver_id'); }
    public function vendor(): BelongsTo { return $this->belongsTo(Vendor::class, 'pickup_vendor_id'); }
    public function statusLogs(): HasMany { return $this->hasMany(DeliveryStatusLog::class); }
    public function proof(): HasOne { return $this->hasOne(DeliveryProof::class); }
    public function earning(): HasOne { return $this->hasOne(DeliveryEarning::class); }
    public function rating(): HasOne { return $this->hasOne(DeliveryRating::class); }
    public function locationLogs(): HasMany { return $this->hasMany(DeliveryLocationLog::class); }

    public const OTP_MAX_ATTEMPTS = 5;

    /** Maximum minutes an OTP stays valid after assignment. */
    public const OTP_TTL_HOURS = 24;

    public const ACTIVE_STATUSES = ['assigned', 'accepted', 'picking_up', 'picked_up', 'out_for_delivery', 'arrived'];

    public function isOtpLocked(): bool
    {
        return $this->delivery_otp_locked_until !== null && $this->delivery_otp_locked_until->isFuture();
    }

    public function canTransitionTo(string $target): bool
    {
        return in_array($target, match ($this->status) {
            'unassigned' => ['assigned', 'awaiting_reassignment', 'cancelled'],
            'awaiting_reassignment' => ['assigned', 'unassigned', 'cancelled'],
            'assigned' => ['accepted', 'cancelled'],
            'accepted' => ['picking_up', 'cancelled'],
            'picking_up' => ['picked_up', 'failed'],
            'picked_up' => ['out_for_delivery', 'failed'],
            'out_for_delivery' => ['arrived', 'failed', 'returned'],
            'arrived' => ['delivered', 'failed'],
            default => [],
        }, true);
    }
}
