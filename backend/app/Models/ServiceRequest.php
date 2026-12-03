<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class ServiceRequest extends Model
{
    use HasFactory;

    protected $fillable = [
        'customer_id',
        'service_id',
        'vendor_id',
        'request_number',
        'request_details',
        'request_status',
        'site_city',
        'site_address',
        'quoted_price',
        'quote_notes',
        'quote_status',
        'rejection_reason',
        'reschedule_reason',
        'request_date',
        'scheduled_date',
        'scheduled_time',
        'estimated_duration_minutes',
        'estimated_arrival_minutes',
        'technician_name',
        'technician_avatar_url',
        'technician_phone',
        'completed_date',
        'received_confirmation',
        'confirmed_at',
    ];

    protected function casts(): array
    {
        return [
            'request_date' => 'datetime',
            'scheduled_date' => 'date',
            'completed_date' => 'datetime',
            'confirmed_at' => 'datetime',
            'quoted_price' => 'decimal:2',
            'estimated_duration_minutes' => 'integer',
            'estimated_arrival_minutes' => 'integer',
            'received_confirmation' => 'boolean',
        ];
    }

    public function customer(): BelongsTo
    {
        return $this->belongsTo(User::class, 'customer_id');
    }

    public function service(): BelongsTo
    {
        return $this->belongsTo(Service::class);
    }

    public function vendor(): BelongsTo
    {
        return $this->belongsTo(Vendor::class);
    }

    public function visitReports(): HasMany
    {
        return $this->hasMany(ServiceVisitReport::class);
    }
}
