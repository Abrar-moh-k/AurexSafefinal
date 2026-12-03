<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class DeliveryStatusLog extends Model
{
    use HasFactory;
    protected $fillable = ['delivery_id', 'actor_user_id', 'from_status', 'to_status', 'note'];
    public function delivery(): BelongsTo { return $this->belongsTo(Delivery::class); }
    public function actor(): BelongsTo { return $this->belongsTo(User::class, 'actor_user_id'); }
}
