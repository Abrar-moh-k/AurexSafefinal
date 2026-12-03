<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * One entry in the complaint timeline.
 *
 * Written by the customer controller on submission and by the admin workflow
 * on every status change, so the customer app can show real progress instead
 * of guessing it from the current status alone.
 */
class ComplaintUpdate extends Model
{
    protected $fillable = [
        'complaint_id',
        'status',
        'note',
        'actor_type',
        'actor_id',
    ];

    public function complaint(): BelongsTo
    {
        return $this->belongsTo(Complaint::class);
    }
}
