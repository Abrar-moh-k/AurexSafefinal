<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class DeliveryDriver extends Model
{
    use HasFactory;

    public const STATUSES = ['pending', 'active', 'suspended', 'rejected', 'documents_required'];

    protected $fillable = [
        'user_id',
        'application_number',
        'city',
        'area',
        'vehicle_type',
        'vehicle_number',
        'identity_data',
        'status',
        'is_available',
        'shift_started_at',
    ];

    protected function casts(): array
    {
        return [
            'identity_data' => 'array',
            'is_available' => 'boolean',
            'shift_started_at' => 'datetime',
        ];
    }

    public function user(): BelongsTo { return $this->belongsTo(User::class); }
    public function deliveries(): HasMany { return $this->hasMany(Delivery::class); }
    public function earnings(): HasMany { return $this->hasMany(DeliveryEarning::class); }
    public function notifications(): HasMany { return $this->hasMany(DeliveryNotification::class); }
    public function shifts(): HasMany { return $this->hasMany(DeliveryShift::class); }
    public function payouts(): HasMany { return $this->hasMany(DeliveryPayout::class); }
    public function documents(): HasMany { return $this->hasMany(DeliveryDocument::class); }
    public function supportTickets(): HasMany { return $this->hasMany(DeliverySupportTicket::class); }
    public function safetyIncidents(): HasMany { return $this->hasMany(DeliverySafetyIncident::class); }
    public function rewards(): HasMany { return $this->hasMany(DeliveryReward::class); }
    public function ratings(): HasMany { return $this->hasMany(DeliveryRating::class); }
    public function locationLogs(): HasMany { return $this->hasMany(DeliveryLocationLog::class); }
    public function deviceTokens(): HasMany { return $this->hasMany(DeliveryDeviceToken::class); }

    public function isActive(): bool
    {
        return $this->status === 'active';
    }
}
