<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class DeliveryMatchingLog extends Model
{
    use HasFactory;

    public const EVENT_EVALUATED = 'evaluated';
    public const EVENT_EXCLUDED = 'excluded';
    public const EVENT_OFFER_SENT = 'offer_sent';
    public const EVENT_ACCEPTED = 'accepted';
    public const EVENT_REJECTED = 'rejected';
    public const EVENT_EXPIRED = 'expired';
    public const EVENT_NO_CANDIDATE = 'no_candidate';
    public const EVENT_MANUAL = 'manual';
    public const EVENT_REASSIGNED = 'reassigned';

    protected $fillable = [
        'delivery_id',
        'delivery_driver_id',
        'excluded',
        'exclusion_reason',
        'event',
        'candidate_rank',
        'score_eta',
        'score_rating',
        'score_completion',
        'score_acceptance',
        'score_workload',
        'score_gps',
        'total_score',
        'offer_id',
        'details',
    ];

    protected function casts(): array
    {
        return [
            'excluded' => 'boolean',
            'score_eta' => 'decimal:2',
            'score_rating' => 'decimal:2',
            'score_completion' => 'decimal:2',
            'score_acceptance' => 'decimal:2',
            'score_workload' => 'decimal:2',
            'score_gps' => 'decimal:2',
            'total_score' => 'decimal:2',
            'details' => 'array',
        ];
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
