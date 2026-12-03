<?php
declare(strict_types=1);
namespace App\Models;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
class DeliveryReward extends Model {
    use HasFactory;
    protected $fillable = ['delivery_driver_id','reward_type','title','amount','progress','target','status','starts_at','ends_at','awarded_at'];
    protected function casts(): array { return ['amount'=>'decimal:2','progress'=>'decimal:2','target'=>'decimal:2','starts_at'=>'datetime','ends_at'=>'datetime','awarded_at'=>'datetime']; }
    public function driver(): BelongsTo { return $this->belongsTo(DeliveryDriver::class, 'delivery_driver_id'); }
}
