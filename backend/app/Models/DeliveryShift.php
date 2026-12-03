<?php
declare(strict_types=1);
namespace App\Models;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
class DeliveryShift extends Model {
    use HasFactory;
    protected $fillable = ['delivery_driver_id','zone','start_at','end_at','status','booked_at','started_at','ended_at'];
    protected function casts(): array { return ['start_at'=>'datetime','end_at'=>'datetime','booked_at'=>'datetime','started_at'=>'datetime','ended_at'=>'datetime']; }
    public function driver(): BelongsTo { return $this->belongsTo(DeliveryDriver::class, 'delivery_driver_id'); }
}
