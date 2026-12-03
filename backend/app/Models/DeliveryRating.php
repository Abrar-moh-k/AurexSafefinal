<?php
declare(strict_types=1);
namespace App\Models;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
class DeliveryRating extends Model {
    use HasFactory;
    protected $fillable = ['delivery_driver_id','delivery_id','customer_id','rating','comment'];
    public function driver(): BelongsTo { return $this->belongsTo(DeliveryDriver::class, 'delivery_driver_id'); }
    public function delivery(): BelongsTo { return $this->belongsTo(Delivery::class); }
}
